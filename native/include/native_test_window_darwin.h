#ifndef VOX_NATIVE_TEST_WINDOW_DARWIN_H
#define VOX_NATIVE_TEST_WINDOW_DARWIN_H
#import <Cocoa/Cocoa.h>
#import <objc/runtime.h>
#include <dlfcn.h>
#include <stdatomic.h>

static NSScreen *native_test_window_screen;
static IMP native_test_window_original_activate;
static IMP native_test_window_original_order;
static IMP native_test_window_original_policy;
static IMP native_test_window_original_main_menu;
static IMP native_test_window_original_window_init;
static IMP native_test_window_original_post_event;
static IMP native_test_window_original_title;
static NSWindow *native_test_window_hidden_host;
static void (*native_test_window_start_hidden)(NSWindow *);

// Snapshot the pointer's display before Sokol activates the application. In a
// mirrored arrangement there is no independent display to move the test onto.
static NSScreen *native_test_window_other_screen(NSArray<NSScreen *> *screens,
    NSPoint pointer, NSScreen *fallback) {
    NSScreen *active = fallback ?: screens.firstObject;
    for (NSScreen *screen in screens) {
        if (NSPointInRect(pointer, screen.frame)) {
            active = screen;
            break;
        }
    }
    for (NSScreen *screen in screens) {
        if (screen != active && !NSEqualRects(screen.frame, active.frame))
            return screen;
    }
    return active;
}

static void native_test_window_position(NSWindow *window, NSScreen *screen) {
    if (!window || !screen) return;
    NSRect visible = screen.visibleFrame;
    NSRect frame = window.frame;
    // Preserve the requested viewport size, including on a smaller display.
    [window setFrameOrigin:NSMakePoint(MAX(NSMinX(visible), NSMaxX(visible) - NSWidth(frame)),
        NSMaxY(visible) - NSHeight(frame))];
}

static void native_test_window_ignore_activation(id application, SEL selector, BOOL flag) {
    (void)application;
    (void)selector;
    (void)flag;
}

static BOOL native_test_window_keep_accessory(id application, SEL selector,
    NSApplicationActivationPolicy policy) {
    (void)application;
    (void)selector;
    (void)policy;
    return YES;
}

static void native_test_window_omit_main_menu(id application, SEL selector, NSMenu *menu) {
    (void)application;
    (void)selector;
    (void)menu;
}

typedef id (*native_test_window_initializer)(id, SEL, NSRect, NSWindowStyleMask, NSBackingStoreType, BOOL);

// The hidden host is never ordered in, so the window server never needs its
// window. AppKit creates a deferred window's device when it first goes on
// screen; layer updates and view snapshots do not need it.
static id native_test_window_defer_device(id window, SEL selector, NSRect rect,
    NSWindowStyleMask style, NSBackingStoreType backing, BOOL deferred) {
    (void)deferred;
    return ((native_test_window_initializer)native_test_window_original_window_init)(window, selector,
        rect, style, backing, YES);
}

// Sokol posts a synthetic application-activated event after creating its
// window, a workaround for focus during a long init callback. AppKit then
// runs its did-become-active work although the window server never
// activated the application: 4.5-13 ms of the hidden capture.
static void native_test_window_post_event(id application, SEL selector, NSEvent *event, BOOL at_start) {
    if (event.type == NSEventTypeAppKitDefined && event.subtype == NSEventSubtypeApplicationActivated) return;
    ((void (*)(id, SEL, NSEvent *, BOOL))native_test_window_original_post_event)(application, selector,
        event, at_start);
}

static void native_test_window_omit_title(id window, SEL selector, NSString *title) {
    (void)window;
    (void)selector;
    (void)title;
}

static BOOL native_test_window_retains(const char *name) {
    const char *value = getenv(name);
    return value && strcmp(value, "1") == 0;
}

static void native_test_window_order(NSWindow *window, SEL selector, id sender) {
    (void)selector;
    if (native_test_window_start_hidden) {
        native_test_window_hidden_host = window;
        // Sokol finishes configuring the display size after this call.
        native_test_window_start_hidden(window);
        return;
    }
    NSScreen *screen = native_test_window_screen;
    if (![[NSScreen screens] containsObject:screen]) screen = window.screen;
    native_test_window_position(window, screen);
    // Key status inside the inactive application preserves caret rendering.
    // Neither call activates the application or replaces the user's focus.
    [window makeKeyWindow];
    [window orderFront:sender];
}

static void native_prepare_test_window_host(void (*start_hidden)(NSWindow *)) {
    if (native_test_window_original_activate) return;
    [NSApplication sharedApplication];
    native_test_window_hidden_host = nil;
    native_test_window_start_hidden = start_hidden;
    // -[NSApplication finishLaunching] treats arguments it does not recognize,
    // such as the page URL, as documents to open, and activates the
    // application to open them. The browser reads its own arguments, and a
    // test launch must not take the user's focus. Activating also cost the
    // hidden capture 6-9 ms of window-server round trips.
    if (!native_test_window_retains("VOX_RETAIN_APPKIT_ARGUMENT_OPEN")) {
        [[NSUserDefaults standardUserDefaults] registerDefaults:@{@"NSTreatUnknownArgumentsAsOpen": @"NO"}];
    }
    if (start_hidden) {
        NSApp.activationPolicy = NSApplicationActivationPolicyAccessory;
        native_test_window_original_policy = method_setImplementation(
            class_getInstanceMethod(NSApplication.class, @selector(setActivationPolicy:)),
            (IMP)native_test_window_keep_accessory);
        // An accessory application has no menu bar. Publishing Sokol's Quit
        // menu to the menu bar agent still took 4-10 ms of the hidden capture.
        if (!native_test_window_retains("VOX_RETAIN_HIDDEN_CAPTURE_MAIN_MENU")) {
            native_test_window_original_main_menu = method_setImplementation(
                class_getInstanceMethod(NSApplication.class, @selector(setMainMenu:)),
                (IMP)native_test_window_omit_main_menu);
        }
        // Creating the server window and AppKit's one-time window-server
        // notification registration took about 13 ms of the hidden capture.
        if (!native_test_window_retains("VOX_RETAIN_HIDDEN_CAPTURE_WINDOW_DEVICE")) {
            native_test_window_original_window_init = method_setImplementation(
                class_getInstanceMethod(NSWindow.class, @selector(initWithContentRect:styleMask:backing:defer:)),
                (IMP)native_test_window_defer_device);
        }
        // Nothing shows or reads the hidden host's title, but each update
        // relaid out AppKit's title cell: about 1.9 ms of Hacker News
        // captures, during Sokol's launch and the document installation.
        // This replacement stays for the hidden host's whole lifetime.
        if (!native_test_window_original_title
            && !native_test_window_retains("VOX_RETAIN_HIDDEN_CAPTURE_WINDOW_TITLE")) {
            native_test_window_original_title = method_setImplementation(
                class_getInstanceMethod(NSWindow.class, @selector(setTitle:)),
                (IMP)native_test_window_omit_title);
        }
        if (!native_test_window_retains("VOX_RETAIN_HIDDEN_CAPTURE_ACTIVATION_EVENT")) {
            native_test_window_original_post_event = method_setImplementation(
                class_getInstanceMethod(NSApplication.class, @selector(postEvent:atStart:)),
                (IMP)native_test_window_post_event);
        }
    } else {
        native_test_window_screen = native_test_window_other_screen(NSScreen.screens,
            NSEvent.mouseLocation, NSScreen.mainScreen);
#if !__has_feature(objc_arc)
        [native_test_window_screen retain];
#endif
    }
    // Sokol unconditionally calls both methods before its init callback. Limit
    // these replacements to test startup, then restore AppKit's implementations.
    native_test_window_original_activate = method_setImplementation(
        class_getInstanceMethod(NSApplication.class, @selector(activateIgnoringOtherApps:)),
        (IMP)native_test_window_ignore_activation);
    native_test_window_original_order = method_setImplementation(
        class_getInstanceMethod(NSWindow.class, @selector(makeKeyAndOrderFront:)),
        (IMP)native_test_window_order);
}

static atomic_int native_test_window_early_connections;
static atomic_int native_test_window_early_metal_devices;

// -[NSApplication init] first creates the process's window-server connection.
// That took about 12 ms of the hidden capture, 80% of it waiting for the
// window server, LaunchServices check-in and TCC. Starting it on a worker as
// soon as the browser knows it will use the hidden host overlaps the wait
// with the rest of its start-up; AppKit then reuses the same connection.
// The hidden host never receives user input, so the early connection is
// limited to it. VOX_RETAIN_MAIN_THREAD_WINDOW_SERVER_CONNECTION=1 leaves
// the connection to AppKit. Returns whether a worker was started.
//
// Sokol's launch handler then created the system default Metal device, about
// 8 ms of display-state queries to the window server on the main thread.
// Metal caches that device, so the worker creates it after the connection
// and Sokol receives the same one (VOX_RETAIN_MAIN_THREAD_METAL_DEVICE=1
// leaves it to Sokol).
bool native_start_hidden_capture_connection(void) {
    if (native_test_window_retains("VOX_RETAIN_MAIN_THREAD_WINDOW_SERVER_CONNECTION")) return false;
    int (*connection)(void) = (int (*)(void))dlsym(RTLD_DEFAULT, "CGSMainConnectionID");
    if (!connection) return false;
    void *(*create_device)(void) = native_test_window_retains("VOX_RETAIN_MAIN_THREAD_METAL_DEVICE") ? NULL
        : (void *(*)(void))dlsym(RTLD_DEFAULT, "MTLCreateSystemDefaultDevice");
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INTERACTIVE, 0), ^{
        if (connection() != 0) atomic_fetch_add(&native_test_window_early_connections, 1);
        if (create_device) {
            void *device = create_device();
            if (device) {
                CFRelease(device);
                atomic_fetch_add(&native_test_window_early_metal_devices, 1);
            }
        }
    });
    return true;
}

void native_prepare_test_window(void) {
    native_prepare_test_window_host(NULL);
}

void native_finish_test_window(void) {
    if (!native_test_window_original_activate) return;
    method_setImplementation(class_getInstanceMethod(NSApplication.class,
        @selector(activateIgnoringOtherApps:)), native_test_window_original_activate);
    method_setImplementation(class_getInstanceMethod(NSWindow.class,
        @selector(makeKeyAndOrderFront:)), native_test_window_original_order);
    if (native_test_window_original_policy) {
        method_setImplementation(class_getInstanceMethod(NSApplication.class,
            @selector(setActivationPolicy:)), native_test_window_original_policy);
        native_test_window_original_policy = NULL;
    }
    if (native_test_window_original_main_menu) {
        method_setImplementation(class_getInstanceMethod(NSApplication.class,
            @selector(setMainMenu:)), native_test_window_original_main_menu);
        native_test_window_original_main_menu = NULL;
    }
    if (native_test_window_original_window_init) {
        method_setImplementation(class_getInstanceMethod(NSWindow.class,
            @selector(initWithContentRect:styleMask:backing:defer:)), native_test_window_original_window_init);
        native_test_window_original_window_init = NULL;
    }
    if (native_test_window_original_post_event) {
        method_setImplementation(class_getInstanceMethod(NSApplication.class,
            @selector(postEvent:atStart:)), native_test_window_original_post_event);
        native_test_window_original_post_event = NULL;
    }
    native_test_window_original_activate = NULL;
    native_test_window_original_order = NULL;
#if !__has_feature(objc_arc)
    [native_test_window_screen release];
#endif
    native_test_window_screen = nil;
}
#endif
