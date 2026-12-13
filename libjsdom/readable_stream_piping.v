// SPDX-License-Identifier: BSD-2-Clause
module libjsdom

import libjs
import platform
import streams

fn (host &Host) pipe_options(mut vm libjs.VM, value libjs.Value) !streams.StreamPipeOptions {
	text_encoding_dictionary(mut vm, value)!
	prevent_abort := text_encoding_member(mut vm, value, 'preventAbort')!.to_boolean()
	prevent_cancel := text_encoding_member(mut vm, value, 'preventCancel')!.to_boolean()
	prevent_close := text_encoding_member(mut vm, value, 'preventClose')!.to_boolean()
	signal_value := text_encoding_member(mut vm, value, 'signal')!
	mut signal := ?&streams.AbortSignal(none)
	if !signal_value.is_undefined() { signal = streams.AbortSignal.from_dom(host.signal_value(mut vm, signal_value)!) }
	return streams.StreamPipeOptions{
		prevent_abort: prevent_abort
		prevent_cancel: prevent_cancel
		prevent_close: prevent_close
		signal: signal
	}
}

fn (mut host Host) pipe_readable_to(mut vm libjs.VM) !libjs.Value {
	mut source := host.readable_stream_receiver(mut vm, vm.this_value())!
	mut destination := host.writable_stream_receiver(mut vm, vm.argument(0))!
	options := host.pipe_options(mut vm, vm.argument(1))!
	return host.wrap_stream_promise(mut vm, source.pipe_to(mut destination, options).as_webidl_promise())
}

fn (mut host Host) install_readable_stream_piping(mut prototype libjs.Object) {
	host.method_attributes(mut prototype, 'pipeTo', 1, fn [host] (mut vm libjs.VM) !libjs.Value {
		persistent := platform.enter_persistent()
		defer { platform.leave_persistent(persistent) }
		mut owner := unsafe { &Host(host) }
		return owner.pipe_readable_to(mut vm) or { owner.reject_stream_operation(mut vm, err) }
	}, stream_method_attributes)
	host.method_attributes(mut prototype, 'pipeThrough', 1, fn [host] (mut vm libjs.VM) !libjs.Value {
		persistent := platform.enter_persistent()
		defer { platform.leave_persistent(persistent) }
		mut owner := unsafe { &Host(host) }
		mut source := host.readable_stream_receiver(mut vm, vm.this_value())!
		pair := vm.argument(0)
		text_encoding_dictionary(mut vm, pair)!
		readable := host.readable_stream_receiver(mut vm, text_encoding_member(mut vm, pair, 'readable')!)!
		writable := host.writable_stream_receiver(mut vm, text_encoding_member(mut vm, pair, 'writable')!)!
		options := host.pipe_options(mut vm, vm.argument(1))!
		result := source.pipe_through(streams.ReadableWritablePair{readable: readable, writable: writable}, options) or {
			return libjs.throw_completion(host.fetch_error_value(mut vm, err))
		}
		return owner.wrap_readable_stream(result, none)
	}, stream_method_attributes)
}
