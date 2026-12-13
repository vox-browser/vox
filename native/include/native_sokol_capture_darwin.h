// Included immediately before _sapp_macos_run. Keep builds that use the
// stock Sokol header on the normal hidden-window path.
#if defined(SOKOL_METAL)
bool vox_has_document_canvas(void) { return true; }
extern bool vox_document_capture_host(void) __attribute__((weak_import));
extern void vox_run_document_canvas(NSView *) __attribute__((weak_import));

static bool vox_sokol_run_document_canvas(void) {
    if (!_sapp.__v_native_render || _sapp.window_width <= 0 || _sapp.window_height <= 0
        || !vox_document_capture_host || !vox_run_document_canvas || !vox_document_capture_host())
        return false;
    // MyView2 drives the same init and native frame callbacks without a
    // window. Leave sapp_isvalid false so window-only services stay idle.
    NSRect bounds = NSMakeRect(0, 0, _sapp.window_width, _sapp.window_height);
    g_view = [[MyView2 alloc] initWithFrame:bounds];
    _sapp.dpi_scale = _sapp.desc.high_dpi ? NSScreen.mainScreen.backingScaleFactor : 1;
    _sapp_macos_mtl_update_framebuffer_dimensions(bounds);
    vox_run_document_canvas(g_view);
    _sapp_call_cleanup();
    _sapp_macos_discard_state();
    _sapp_discard_state();
    return true;
}
#endif
