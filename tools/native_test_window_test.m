#include <assert.h>
#include "../native/include/native_test_window_darwin.h"

@interface TestDisplay : NSObject
@property NSRect frame;
@property NSRect visibleFrame;
@end
@implementation TestDisplay
@end

static NSScreen *display(CGFloat x, CGFloat y, CGFloat width, CGFloat height) {
    TestDisplay *screen = [TestDisplay new];
    screen.frame = NSMakeRect(x, y, width, height);
    screen.visibleFrame = NSInsetRect(screen.frame, 10, 25);
    return (NSScreen *)screen;
}

static NSWindow *started_host;

static void start_hidden_capture(NSWindow *window) {
    assert(!window.visible);
    started_host = window;
}

int main(void) {
    @autoreleasepool {
        // Before anything else uses AppKit: the hidden host's window-server
        // connection comes from a worker, and NSApplication reuses it.
        BOOL main_thread_connection = native_test_window_retains("VOX_RETAIN_MAIN_THREAD_WINDOW_SERVER_CONNECTION");
        assert(native_start_hidden_capture_connection() == !main_thread_connection);
        // Metal's default device is created after the connection where Metal is loaded.
        void *(*create_device)(void) = (void *(*)(void))dlsym(RTLD_DEFAULT, "MTLCreateSystemDefaultDevice");
        BOOL early_device = create_device && !main_thread_connection
            && !native_test_window_retains("VOX_RETAIN_MAIN_THREAD_METAL_DEVICE");
        for (int attempt = 0; attempt < 500 && !main_thread_connection
             && (atomic_load(&native_test_window_early_connections) == 0
                 || atomic_load(&native_test_window_early_metal_devices) != (early_device ? 1 : 0)); ++attempt) usleep(10000);
        assert(atomic_load(&native_test_window_early_connections) == (main_thread_connection ? 0 : 1));
        assert(atomic_load(&native_test_window_early_metal_devices) == (early_device ? 1 : 0));
        if (early_device) {
            void *first = create_device(), *second = create_device();
            assert(first && first == second);
            CFRelease(first); CFRelease(second);
        }
        int (*connection)(void) = (int (*)(void))dlsym(RTLD_DEFAULT, "CGSMainConnectionID");
        int early_connection = main_thread_connection ? 0 : connection();
        NSScreen *primary = display(0, 0, 1920, 1080);
        NSScreen *left = display(-1440, 0, 1440, 900);
        NSScreen *above = display(0, 1080, 1920, 1080);
        NSScreen *mirror = display(0, 0, 1920, 1080);
        assert(native_test_window_other_screen(@[primary, left], NSMakePoint(100, 100), primary) == left);
        assert(native_test_window_other_screen(@[primary, left], NSMakePoint(-100, 100), primary) == primary);
        assert(native_test_window_other_screen(@[primary, above], NSMakePoint(100, 1500), primary) == primary);
        assert(native_test_window_other_screen(@[primary], NSMakePoint(100, 100), primary) == primary);
        assert(native_test_window_other_screen(@[primary, mirror], NSMakePoint(100, 100), primary) == primary);
        assert(native_test_window_other_screen(@[], NSZeroPoint, nil) == nil);
        // A pointer in a gap uses the display known to AppKit.
        assert(native_test_window_other_screen(@[primary, left], NSMakePoint(4000, 4000), left) == primary);

        [NSApplication sharedApplication];
        assert(connection() != 0 && (main_thread_connection || connection() == early_connection));
        pid_t foreground = NSWorkspace.sharedWorkspace.frontmostApplication.processIdentifier;
        assert(foreground != getpid());
        IMP activate = method_getImplementation(class_getInstanceMethod(NSApplication.class,
            @selector(activateIgnoringOtherApps:)));
        IMP order = method_getImplementation(class_getInstanceMethod(NSWindow.class,
            @selector(makeKeyAndOrderFront:)));
        IMP policy = method_getImplementation(class_getInstanceMethod(NSApplication.class,
            @selector(setActivationPolicy:)));
        IMP main_menu = method_getImplementation(class_getInstanceMethod(NSApplication.class,
            @selector(setMainMenu:)));
        IMP window_init = method_getImplementation(class_getInstanceMethod(NSWindow.class,
            @selector(initWithContentRect:styleMask:backing:defer:)));
        IMP post_event = method_getImplementation(class_getInstanceMethod(NSApplication.class,
            @selector(postEvent:atStart:)));
        IMP set_title = method_getImplementation(class_getInstanceMethod(NSWindow.class, @selector(setTitle:)));
        NSScreen *expected = native_test_window_other_screen(NSScreen.screens,
            NSEvent.mouseLocation, NSScreen.mainScreen);
        const char *show = getenv("VOX_SHOW_TEST_WINDOW");
        BOOL windowed = show && strcmp(show, "1") == 0;
        if (windowed) {
            native_prepare_test_window();
            assert(native_test_window_screen == expected);
        } else {
            native_prepare_test_window_host(start_hidden_capture);
        }
        native_prepare_test_window(); // Repeated preparation keeps the installed mode and saved IMPs.
        // finishLaunching must not open the page URL as a document, which activates the application.
        id argument_open = [NSUserDefaults.standardUserDefaults objectForKey:@"NSTreatUnknownArgumentsAsOpen"];
        if (native_test_window_retains("VOX_RETAIN_APPKIT_ARGUMENT_OPEN")) {
            assert(argument_open == nil);
        } else {
            assert([argument_open isEqual:@"NO"]);
        }
        // The hidden host drops Sokol's synthetic activation event; other events still post.
        BOOL drops_activation = !windowed && !native_test_window_retains("VOX_RETAIN_HIDDEN_CAPTURE_ACTIVATION_EVENT");
        NSEvent *activation = [NSEvent otherEventWithType:NSEventTypeAppKitDefined location:NSZeroPoint
            modifierFlags:0x40 timestamp:0 windowNumber:0 context:nil
            subtype:NSEventSubtypeApplicationActivated data1:0 data2:0];
        NSEvent *defined = [NSEvent otherEventWithType:NSEventTypeApplicationDefined location:NSZeroPoint
            modifierFlags:0 timestamp:0 windowNumber:0 context:nil subtype:7 data1:0 data2:0];
        [NSApp postEvent:activation atStart:YES];
        [NSApp postEvent:defined atStart:NO];
        BOOL saw_activation = NO, saw_defined = NO;
        for (NSEvent *event; (event = [NSApp nextEventMatchingMask:NSEventMaskAppKitDefined | NSEventMaskApplicationDefined
                                  untilDate:[NSDate distantPast] inMode:NSDefaultRunLoopMode dequeue:YES]);) {
            saw_activation |= event.type == NSEventTypeAppKitDefined && event.subtype == NSEventSubtypeApplicationActivated;
            saw_defined |= event.type == NSEventTypeApplicationDefined && event.subtype == 7;
        }
        assert(saw_defined && saw_activation == !drops_activation);
        // The hidden accessory host has no menu bar; Sokol's Quit menu is not published.
        NSMenu *menu = [[NSMenu alloc] init];
        NSApp.mainMenu = menu;
        assert((NSApp.mainMenu == menu) == (windowed || native_test_window_retains("VOX_RETAIN_HIDDEN_CAPTURE_MAIN_MENU")));
        NSApp.activationPolicy = NSApplicationActivationPolicyRegular;
        [NSApp activateIgnoringOtherApps:YES]; // Sokol startup sequence
        NSWindow *window = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, 800, 600)
            styleMask:NSWindowStyleMaskTitled backing:NSBackingStoreBuffered defer:NO];
        window.releasedWhenClosed = NO;
        // The hidden host's window has no window-server device until it goes on screen.
        BOOL device_deferred = !windowed && !native_test_window_retains("VOX_RETAIN_HIDDEN_CAPTURE_WINDOW_DEVICE");
        assert((window.windowNumber <= 0) == device_deferred);
        [window makeKeyAndOrderFront:nil];
        assert((window.windowNumber <= 0) == device_deferred);
        // The hidden host never shows a title, so it never sets one.
        BOOL omits_title = !windowed && !native_test_window_retains("VOX_RETAIN_HIDDEN_CAPTURE_WINDOW_TITLE");
        window.title = @"Vox title";
        assert([window.title isEqualToString:@"Vox title"] == !omits_title);
        assert(window.visible == windowed);
        if (!windowed) {
            assert(started_host == window && native_test_window_hidden_host == window);
            assert(NSApp.activationPolicy == NSApplicationActivationPolicyAccessory);
            native_test_window_position(window, expected);
        }
        NSSize size = window.frame.size;
        assert(fabs(NSMaxY(window.frame) - NSMaxY(expected.visibleFrame)) < 1);
        assert(fabs(NSMinX(window.frame) - MAX(NSMinX(expected.visibleFrame),
            NSMaxX(expected.visibleFrame) - size.width)) < 1);
        assert(window.contentView.bounds.size.width == 800);
        assert(window.contentView.bounds.size.height == 600);
        // Exercise the same view-snapshot mechanism while the app is inactive.
        NSBitmapImageRep *bitmap = [window.contentView bitmapImageRepForCachingDisplayInRect:window.contentView.bounds];
        [window.contentView cacheDisplayInRect:window.contentView.bounds toBitmapImageRep:bitmap];
        assert(bitmap.pixelsWide > 0 && bitmap.pixelsHigh > 0);
        [NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.1]];
        assert(NSWorkspace.sharedWorkspace.frontmostApplication.processIdentifier == foreground);
        assert(!NSApp.active);
        native_finish_test_window();
        native_finish_test_window();
        assert(method_getImplementation(class_getInstanceMethod(NSApplication.class,
            @selector(activateIgnoringOtherApps:))) == activate);
        assert(method_getImplementation(class_getInstanceMethod(NSWindow.class,
            @selector(makeKeyAndOrderFront:))) == order);
        assert(method_getImplementation(class_getInstanceMethod(NSApplication.class,
            @selector(setActivationPolicy:))) == policy);
        assert(method_getImplementation(class_getInstanceMethod(NSApplication.class,
            @selector(setMainMenu:))) == main_menu);
        assert(method_getImplementation(class_getInstanceMethod(NSWindow.class,
            @selector(initWithContentRect:styleMask:backing:defer:))) == window_init);
        assert(method_getImplementation(class_getInstanceMethod(NSApplication.class,
            @selector(postEvent:atStart:))) == post_event);
        // Title updates stay omitted after startup in the hidden host.
        assert((method_getImplementation(class_getInstanceMethod(NSWindow.class, @selector(setTitle:)))
            == set_title) == !omits_title);
        NSWindow *later = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, 100, 100)
            styleMask:NSWindowStyleMaskTitled backing:NSBackingStoreBuffered defer:NO];
        assert(later.windowNumber > 0);
        [later release];
        NSApp.mainMenu = menu;
        assert(NSApp.mainMenu == menu);
        NSApp.mainMenu = nil;
        [menu release];
        // Positioning preserves an oversized viewport instead of resizing it.
        [window setContentSize:NSMakeSize(2200, 600)];
        native_test_window_position(window, left);
        assert(window.contentView.bounds.size.width == 2200);
        assert(NSMinX(window.frame) == NSMinX(left.visibleFrame));
        [window close];
        [window release];
        printf("PASS display selection, viewport placement, inactive capture, argument, activation, menu, title and window-device policy, early connection and startup-hook restoration (%lu live displays)\n",
            (unsigned long)NSScreen.screens.count);
        [primary release];
        [left release];
        [above release];
        [mirror release];
    }
}
