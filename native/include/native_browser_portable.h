#pragma once
#include <glib.h>
#include "../../platform/native_state.h"

// Workers wake the browser too, so count the requests atomically.
VOX_NATIVE_STATE gint vox_browser_frame_requests;

// The portable GG shell has a continuous frame callback. GLib sources are
// drained there, and also by synchronous translated event-loop spins.
static void native_wake_browser(void) {
    g_atomic_int_inc(&vox_browser_frame_requests);
    g_main_context_wakeup(g_main_context_default());
}
static int native_browser_frame_requests(void) { return g_atomic_int_get(&vox_browser_frame_requests); }

// Video frame decoding currently belongs to the macOS media adapter.
static unsigned char *native_decode_video_frame(const char *path, double seconds,
    int *width, int *height, int *pitch) {
    (void)path; (void)seconds; (void)width; (void)height; (void)pitch;
    return NULL;
}
static void native_free_video_frame(unsigned char *pixels) { g_free(pixels); }
