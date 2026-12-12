// Compile with the staged sokol_app.h first on the include path.
#define SOKOL_APP_IMPL
#define SOKOL_METAL
#define SOKOL_NO_ENTRY
#include "sokol_app.h"
#include <unistd.h>
#include <assert.h>

bool vox_document_capture_host(void) { return true; }

static int frames;

static void verify_cleanup(void) {
    assert(frames == 2);
    puts("PASS hidden document host, frame callbacks and cleanup");
}

static void draw(void) {
    assert(!sapp_isvalid());
    frames++;
}

void vox_run_document_canvas(NSView *view) {
    assert(vox_has_document_canvas());
    assert(_sapp.macos.view == nil && view.window == nil);
    assert(view.bounds.size.width == 800 && view.bounds.size.height == 600);
    assert(sapp_width() == 800 && sapp_height() == 600);
    view.layer = [CALayer layer];
    view.wantsLayer = YES;
    assert(view.layer);
    [view drawRect:view.bounds];
    [view drawRect:view.bounds];
}

int main(void) {
    @autoreleasepool {
        alarm(10);
        sapp_run(&(sapp_desc){.width=800, .height=600, .__v_native_render=true,
                              .frame_cb=draw, .cleanup_cb=verify_cleanup});
    }
    return 0;
}
