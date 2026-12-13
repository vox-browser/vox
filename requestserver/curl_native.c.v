// Services/RequestServer/{CURL,ConnectionFromClient,Request}.cpp native ABI.
module requestserver

// macOS resolves libcurl on first use in curl_bridge.h.
#flag linux -lcurl
#flag windows -lcurl
#flag windows -lpthread
#flag darwin -framework CoreFoundation
#include "curl_bridge.h"
#include "curl_net_thread.h"

fn C.vox_curl_global_init(flags i64) i32
fn C.vox_curl_multi_init() voidptr
fn C.vox_curl_multi_cleanup(handle voidptr) i32
fn C.vox_curl_multi_socket_action(handle voidptr, socket i32, events i32, running &i32) i32
fn C.vox_curl_multi_add_handle(multi voidptr, easy voidptr) i32
fn C.vox_curl_multi_remove_handle(multi voidptr, easy voidptr) i32
fn C.vox_curl_easy_init() voidptr
fn C.vox_curl_server_trust(handle voidptr, bundle &char) i32
fn C.vox_curl_easy_cleanup(handle voidptr)
fn C.vox_curl_easy_pause(handle voidptr, flags i32) i32
fn C.vox_curl_slist_append(list voidptr, value &char) voidptr
fn C.vox_curl_slist_free_all(list voidptr)
fn C.vox_curl_setopt_long(handle voidptr, option i32, value i64) i32
fn C.vox_curl_setopt_pointer(handle voidptr, option i32, value voidptr) i32
fn C.vox_curl_setopt_write(handle voidptr, option i32, callback fn (voidptr, uint, uint, voidptr) uint) i32
fn C.vox_curl_multi_setopt_pointer(handle voidptr, option i32, value voidptr) i32
fn C.vox_curl_multi_setopt_long(handle voidptr, option i32, value i64) i32
fn C.vox_curl_multi_setopt_socket(handle voidptr, callback fn (voidptr, i32, i32, voidptr, voidptr) i32) i32
fn C.vox_curl_multi_setopt_timer(handle voidptr, callback fn (voidptr, i64, voidptr) i32) i32
fn C.vox_curl_next_completion(handle voidptr, result &i32) voidptr
fn C.vox_curl_status(handle voidptr) i64
fn C.vox_curl_version(handle voidptr) i64
fn C.vox_curl_num_connects(handle voidptr) i64
fn C.vox_curl_time(handle voidptr, option i32) i64
fn C.vox_curl_queue_time(handle voidptr) i64
fn C.vox_curl_socket_create(owner voidptr, socket i32, callback fn (voidptr, i32, i32)) voidptr
fn C.vox_curl_socket_set_enabled(descriptor voidptr, flags i32)
fn C.vox_curl_socket_destroy(descriptor voidptr)
fn C.vox_curl_library_loaded() i32

@[typedef]
struct C.VoxNetTimes {
	status        i64
	version       i64
	connects      i64
	queue         i64
	lookup        i64
	connect       i64
	secure        i64
	pretransfer   i64
	starttransfer i64
	total         i64
}

fn C.vox_net_engine_create(owner voidptr, deliver fn (voidptr), total_connections i64, host_connections i64) voidptr
fn C.vox_net_engine_close(engine voidptr)
fn C.vox_net_transfer_create(engine voidptr, easy voidptr, headers voidptr, owner voidptr) voidptr
fn C.vox_net_transfer_add(transfer voidptr)
fn C.vox_net_transfer_pause(transfer voidptr, paused i32)
fn C.vox_net_transfer_remove(transfer voidptr)
fn C.vox_net_transfer_times(transfer voidptr) &C.VoxNetTimes
fn C.vox_net_next_ready(engine voidptr, events &voidptr, owner &voidptr) voidptr
fn C.vox_net_event_next(event voidptr) voidptr
fn C.vox_net_event_kind(event voidptr) i32
fn C.vox_net_event_result(event voidptr) i32
fn C.vox_net_event_status(event voidptr) i64
fn C.vox_net_event_bytes(event voidptr) voidptr
fn C.vox_net_event_length(event voidptr) i64
fn C.vox_net_event_free(event voidptr)

// C++ VERIFY checks follow the native call. V removes assert expressions in
// production, so native mutations must execute before this ordinary check.
fn check_curl_result(result int, expected int) {
	if result != expected { panic('Native curl call failed (${result}, expected ${expected})') }
}
