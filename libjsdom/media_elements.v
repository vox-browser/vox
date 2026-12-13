// SPDX-License-Identifier: BSD-2-Clause
module libjsdom

import dom
import html
import libjs
import math
import platform

fn (host &Host) media_element_receiver(mut vm libjs.VM) !&html.HTMLMediaElement {
	element := host.element(mut vm)!
	persistent := platform.enter_persistent()
	defer { platform.leave_persistent(persistent) }
	return html.html_media_element_for_dom_element(element) or {
		return vm.throw_error(.type_error, 'Expected an HTMLMediaElement')
	}
}

fn (mut host Host) install_media_elements() ! {
	mut prototype := host.html_element_prototypes['HTMLMediaElement'] or {
		return error('Missing HTMLMediaElement prototype')
	}
	host.install_media_time_ranges(mut prototype)
	attributes := libjs.attribute_writable | libjs.attribute_enumerable | libjs.attribute_configurable
	host.method_attributes(mut prototype, 'load', 0, fn [host] (mut vm libjs.VM) !libjs.Value {
		mut media := host.media_element_receiver(mut vm)!
		persistent := platform.enter_persistent()
		defer { platform.leave_persistent(persistent) }
		mut owner := unsafe { &Host(host) }
		media.load() or { return owner.dom_error(mut vm, err) }
		owner.changed()
		return libjs.js_undefined()
	}, attributes)
	host.method_attributes(mut prototype, 'play', 0, fn [host] (mut vm libjs.VM) !libjs.Value {
		mut media := host.media_element_receiver(mut vm) or {
			return host.reject_dom_promise(mut vm, err)
		}
		persistent := platform.enter_persistent()
		defer { platform.leave_persistent(persistent) }
		promise := media.play().webidl_promise() or { return error('Media play requires a WebIDL promise') }
		mut owner := unsafe { &Host(host) }
		owner.changed()
		return owner.bind_native_void_promise(mut vm, promise, true)
	}, attributes)
	host.method_attributes(mut prototype, 'pause', 0, fn [host] (mut vm libjs.VM) !libjs.Value {
		mut media := host.media_element_receiver(mut vm)!
		persistent := platform.enter_persistent()
		defer { platform.leave_persistent(persistent) }
		media.pause()
		mut owner := unsafe { &Host(host) }
		owner.changed()
		return libjs.js_undefined()
	}, attributes)
	host.method_attributes(mut prototype, 'canPlayType', 1, fn [host] (mut vm libjs.VM) !libjs.Value {
		media := host.media_element_receiver(mut vm)!
		if vm.argument_count() == 0 { return vm.throw_error(.type_error, 'canPlayType requires a media type') }
		mime_type := vm.argument(0).to_primitive_string(mut vm)!.str()
		result := match media.can_play_type(mime_type) {
			.empty { '' }
			.maybe { 'maybe' }
			.probably { 'probably' }
		}
		return libjs.Value.from_string(vm.create_string_from_str(result))
	}, attributes)
	for name in ['currentSrc', 'duration', 'paused', 'seeking', 'ended', 'readyState', 'networkState'] {
		host.accessor(mut prototype, name, fn [host, name] (mut vm libjs.VM) !libjs.Value {
			media := host.media_element_receiver(mut vm)!
			return match name {
				'currentSrc' { libjs.Value.from_string(vm.create_string_from_str(media.current_src())) }
				'duration' { libjs.Value.from_f64(media.duration()) }
				'paused' { libjs.Value.from_bool(media.paused()) }
				'seeking' { libjs.Value.from_bool(media.seeking()) }
				'ended' { libjs.Value.from_bool(media.ended()) }
				'readyState' { libjs.Value.from_i32(i32(media.ready_state())) }
				else { libjs.Value.from_i32(i32(media.network_state())) }
			}
		}, unsafe { nil })
	}
	host.accessor(mut prototype, 'muted', fn [host] (mut vm libjs.VM) !libjs.Value {
		return libjs.Value.from_bool(host.media_element_receiver(mut vm)!.muted())
	}, fn [host] (mut vm libjs.VM) !libjs.Value {
		mut media := host.media_element_receiver(mut vm)!
		persistent := platform.enter_persistent()
		defer { platform.leave_persistent(persistent) }
		media.set_muted(vm.argument(0).to_boolean())
		mut owner := unsafe { &Host(host) }
		owner.changed()
		return libjs.js_undefined()
	})
	for name in ['currentTime', 'volume'] {
		host.accessor(mut prototype, name, fn [host, name] (mut vm libjs.VM) !libjs.Value {
			media := host.media_element_receiver(mut vm)!
			return libjs.Value.from_f64(if name == 'currentTime' { media.current_time() } else { media.volume() })
		}, fn [host, name] (mut vm libjs.VM) !libjs.Value {
			mut media := host.media_element_receiver(mut vm)!
			value := vm.argument(0).to_number(mut vm)!.as_double()
			if !math.is_finite(value) { return vm.throw_error(.type_error, name + ' requires a finite double') }
			persistent := platform.enter_persistent()
			defer { platform.leave_persistent(persistent) }
			mut owner := unsafe { &Host(host) }
			if name == 'currentTime' {
				media.set_current_time(value)
			} else {
				media.set_volume(value) or { return owner.dom_error(mut vm, err) }
			}
			owner.changed()
			return libjs.js_undefined()
		})
	}
	mut video_prototype := host.html_element_prototypes['HTMLVideoElement'] or {
		return error('Missing HTMLVideoElement prototype')
	}
	for name in ['videoWidth', 'videoHeight'] {
		host.accessor(mut video_prototype, name, fn [host, name] (mut vm libjs.VM) !libjs.Value {
			element := host.form_control_receiver(mut vm, 'video')!
			persistent := platform.enter_persistent()
			defer { platform.leave_persistent(persistent) }
			video := html.html_video_element_model_for_dom_element(unsafe { &dom.HTMLVideoElement(element) })
			return libjs.Value.from_f64(if name == 'videoWidth' { video.video_width() } else { video.video_height() })
		}, unsafe { nil })
	}
}
