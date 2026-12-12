// Compile with the staged sokol_app.h first on the include path.
#define SOKOL_APP_IMPL
#define SOKOL_METAL
#define SOKOL_NO_ENTRY
#include "sokol_app.h"
#include "../native/include/native_test_window_darwin.h"
#include <assert.h>

bool vox_document_capture_host(void) { return true; }

static int frames;

static void verify_cleanup(void) {
    assert(frames == 2);
    puts("PASS hidden document host, frame callbacks and cleanup");
}

static void draw(void) {
    assert(sapp_isvalid());
    frames++;
}

static void start(NSWindow *window) {
    dispatch_async(dispatch_get_main_queue(), ^{
        native_finish_test_window();
        assert(!window.visible && window.windowNumber <= 0);
        assert(_sapp.macos.view == nil);
        assert(g_view.window == window);
        assert(g_view.bounds.size.width == 800 && g_view.bounds.size.height == 600);
        assert(sapp_width() == 800 && sapp_height() == 600);
        [g_view drawRect:g_view.bounds];
        [g_view drawRect:g_view.bounds];
        [NSApp terminate:nil];
    });
}

int main(void) {
    @autoreleasepool {
        alarm(10);
        native_prepare_test_window_host(start);
        sapp_run(&(sapp_desc){.width=800, .height=600, .__v_native_render=true,
                              .frame_cb=draw, .cleanup_cb=verify_cleanup});
    }
    return 1;
}
