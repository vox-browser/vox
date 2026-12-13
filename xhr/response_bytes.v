module xhr

import os
import platform

const retain_xhr_body_growth = os.getenv('VOX_RETAIN_XHR_BODY_GROWTH') != ''
const xhr_body_workspace_diagnostics = os.getenv('VOX_XHR_BODY_WORKSPACE_DIAGNOSTICS') != ''
const xhr_body_workspace_threshold = 16 * 1024

fn (mut request XMLHttpRequest) append_received_bytes(bytes []u8) {
	$if prealloc {
		if request.received_byte_workspace_ == unsafe { nil } && !retain_xhr_body_growth
			&& request.received_bytes.len + bytes.len >= xhr_body_workspace_threshold
			&& platform.arena_thread_is_current() {
			if mut document := request.global_object_.associated_document {
				if document.native_storage() != unsafe { nil } {
					if !request.response_byte_cleanup_registered_ {
						entry := platform.enter_persistent()
						document.add_native_storage_cleanup(fn [mut request] () {
							request.retire_received_byte_workspace(false)
						})
						platform.leave_persistent(entry)
						request.response_byte_cleanup_registered_ = true
					}
					request.received_byte_workspace_ = platform.new_arena('XHR response bytes')
					entry := request.received_byte_workspace_.enter()
					request.received_bytes = request.received_bytes.clone()
					request.received_byte_workspace_.leave(entry)
				}
			}
		}
		if request.received_byte_workspace_ != unsafe { nil } {
			entry := request.received_byte_workspace_.enter()
			request.received_bytes << bytes
			request.received_byte_workspace_.leave(entry)
			return
		}
	}
	request.received_bytes << bytes
}

// Progress callbacks can still read all received bytes while the request is
// loading. Completion publishes one exact copy before retiring its growth
// buffers. Cancellation and reopen can discard those buffers immediately.
fn (mut request XMLHttpRequest) retire_received_byte_workspace(keep_bytes bool) {
	$if prealloc {
		mut workspace := request.received_byte_workspace_
		if workspace == unsafe { nil } { return }
		if xhr_body_workspace_diagnostics {
			eprintln('VOX_XHR_BODY_WORKSPACE used=${workspace.usage().used} response=${request.received_bytes.len} completed=${keep_bytes}')
		}
		mut retained := []u8{}
		if keep_bytes {
			retained = []u8{len: request.received_bytes.len}
			copy(mut retained, request.received_bytes)
		}
		request.received_byte_workspace_ = unsafe { nil }
		request.received_bytes = unsafe { retained }
		workspace.release()
	}
}
