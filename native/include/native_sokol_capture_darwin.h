// Included in _sapp_macos_run after the application delegate is installed.
// Only Vox's hidden document host supplies this entry point. Other Sokol
// consumers of the staged module keep the ordinary launch path.
#if defined(SOKOL_METAL)
extern bool vox_document_capture_host(void) __attribute__((weak_import));
if (_sapp.__v_native_render && _sapp.window_width > 0 && _sapp.window_height > 0
    && vox_document_capture_host && vox_document_capture_host()) {
    // The native canvas drives init and frame callbacks itself. The hidden
    // window never presents a drawable, tracks input or receives a menu.
    NSRect bounds = NSMakeRect(0, 0, _sapp.window_width, _sapp.window_height);
    _sapp.macos.window = [[_sapp_macos_window alloc] initWithContentRect:bounds
        styleMask:NSWindowStyleMaskBorderless backing:NSBackingStoreBuffered defer:YES];
    _sapp.macos.window.releasedWhenClosed = NO;
    _sapp.macos.mtl_device = MTLCreateSystemDefaultDevice();
    g_view = [[MyView2 alloc] initWithFrame:bounds];
    g_view.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
    [_sapp.macos.window.contentView addSubview:g_view];
    _sapp.dpi_scale = _sapp.desc.high_dpi ? _sapp.macos.window.backingScaleFactor : 1;
    _sapp_macos_mtl_update_framebuffer_dimensions(bounds);
    _sapp.valid = true;
    if (getenv("VOX_PROFILE_INSTRUCTIONS"))
        fprintf(stderr, "Vox capture host: native document canvas\n");
    // The hidden host intercepts this call and queues the first canvas
    // update. Its timers and subsequent frames run on the main queue.
    [_sapp.macos.window makeKeyAndOrderFront:nil];
    for (;;) {
        @autoreleasepool {
            CFRunLoopRunInMode(kCFRunLoopDefaultMode, 60, true);
        }
    }
}
#endif
