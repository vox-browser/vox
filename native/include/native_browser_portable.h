#pragma once
#include <glib.h>
#include "../../platform/native_state.h"

// Every wake asks for a frame callback, which polls documents and workers.
// Shell requests also ask for new pixels. Workers wake the browser too.
VOX_NATIVE_STATE gint vox_browser_wakes;
VOX_NATIVE_STATE gint vox_browser_repaint_requests;

// The portable GG shell has a continuous frame callback. GLib sources are
// drained there, and also by synchronous translated event-loop spins.
static void native_wake_browser(void) {
    g_atomic_int_inc(&vox_browser_wakes);
    g_main_context_wakeup(g_main_context_default());
}
static int native_browser_wakes(void) { return g_atomic_int_get(&vox_browser_wakes); }
static void native_request_browser_repaint(void) { g_atomic_int_inc(&vox_browser_repaint_requests); }
static int native_browser_repaint_requests(void) { return g_atomic_int_get(&vox_browser_repaint_requests); }

// Video frame decoding currently belongs to the macOS media adapter.
static unsigned char *native_decode_video_frame(const char *path, double seconds,
    int *width, int *height, int *pitch) {
    (void)path; (void)seconds; (void)width; (void)height; (void)pitch;
    return NULL;
}
static void native_free_video_frame(unsigned char *pixels) { g_free(pixels); }
