#import <Cocoa/Cocoa.h>
#import <QuartzCore/QuartzCore.h>
#include <errno.h>
#include <unistd.h>
#include <libproc.h>
#include <mach-o/dyld.h>
#include <objc/runtime.h>

// Injected into every tab, including children. Drive the actual native tab
// controls and address editor; the test host never edits session state.
static BOOL executable_image_removed;

static int tab_test_proc_pidpath(int pid, void *buffer, uint32_t size) {
    if (executable_image_removed && pid == getpid()) {
        errno = ENOENT;
        return 0;
    }
    return proc_pidpath(pid, buffer, size);
}

__attribute__((used, section("__DATA,__interpose")))
static const struct { const void *replacement; const void *original; } proc_pidpath_interpose = {
    (const void *)tab_test_proc_pidpath, (const void *)proc_pidpath,
};

static NSView *find_view(NSView *view, NSString *className) {
    if ([view isKindOfClass:NSClassFromString(className)]) return view;
    for (NSView *child in view.subviews) { NSView *found=find_view(child,className); if(found)return found; }
    return nil;
}
static NSView *find_id(NSView *view, NSString *identifier) {
    if ([view.identifier isEqualToString:identifier]) return view;
    for (NSView *child in view.subviews) { NSView *found=find_id(child,identifier); if(found)return found; }
    return nil;
}
static NSTextField *find_address(NSView *view) {
    if ([view isKindOfClass:NSTextField.class] && [(NSTextField *)view isEditable]) return (NSTextField *)view;
    for(NSView *child in view.subviews){ NSTextField *found=find_address(child); if(found)return found; }
    return nil;
}
static void command_new_tab(NSWindow *window) {
    for (NSNumber *type in @[@(NSEventTypeKeyDown), @(NSEventTypeKeyUp)]) {
        [NSApp sendEvent:[NSEvent keyEventWithType:type.unsignedIntegerValue location:NSZeroPoint
            modifierFlags:NSEventModifierFlagCommand timestamp:NSProcessInfo.processInfo.systemUptime
            windowNumber:window.windowNumber context:nil characters:@"t"
            charactersIgnoringModifiers:@"t" isARepeat:NO keyCode:17]];
    }
}
static void poll(void) {
    NSString *directory = @(getenv("VOX_TAB_PROBE_DIR"));
    NSString *prefix = [directory stringByAppendingPathComponent:@(getpid()).stringValue];
    for (NSWindow *window in NSApp.windows) {
        NSView *strip=find_id(window.contentView,@"tab-strip");
        NSTextField *address=find_address(window.contentView);
        NSView *page=find_view(window.contentView,@"MyView2");
        if(!strip || !address || !page)continue;
        NSString *commandPath=[prefix stringByAppendingString:@".command.json"];
        NSDictionary *command=[NSJSONSerialization JSONObjectWithData:[NSData dataWithContentsOfFile:commandPath] ?: [NSData data] options:0 error:nil];
        if(command) {
            [[NSFileManager defaultManager] removeItemAtPath:commandPath error:nil];
            NSString *action=command[@"action"];
            NSInteger index=[command[@"index"] integerValue];
            if([action isEqual:@"new"]) [(NSButton *)find_id(strip,@"tab-new") performClick:nil];
            else if ([action isEqual:@"command-new"] || [action isEqual:@"command-new-from-address"]) {
                NSView *responder = [action isEqual:@"command-new-from-address"]
                    ? address : find_view(window.contentView, @"_sapp_macos_view");
                if (![window makeFirstResponder:responder]) abort();
                // A publisher can unlink the mapped executable while the
                // original launch path still points to a working bundle.
                executable_image_removed = [command[@"executable_image_removed"] boolValue];
                // CLOCK_UPTIME_RAW, the tab-switch sampler's clock.
                [@(clock_gettime_nsec_np(CLOCK_UPTIME_RAW)).stringValue
                    writeToFile:[prefix stringByAppendingString:@".command-time"] atomically:YES
                    encoding:NSUTF8StringEncoding error:nil];
                command_new_tab(window);
            }
            else if([action isEqual:@"select"]) {
                NSView *tab=find_id(strip,[NSString stringWithFormat:@"tab-%ld",(long)index]);
                // Exercise the same UI2 accessibility action as keyboard/assistive input.
                [tab accessibilityPerformPress];
            }
            else if([action isEqual:@"close"]) [(NSButton *)find_id(strip,[NSString stringWithFormat:@"tab-close:%ld",(long)index]) performClick:nil];
            else if([action isEqual:@"navigate"]) {
                address.stringValue=command[@"url"];
                [NSApp sendAction:address.action to:address.target from:address];
            } else if([action isEqual:@"window-close"]) [window performClose:nil];
            else if([action isEqual:@"reopen"]) {
                // Send the same reopen Apple event as LaunchServices, addressed
                // to this hidden process even if other Vox groups are running.
                NSAppleEventDescriptor *event = [NSAppleEventDescriptor
                    appleEventWithEventClass:kCoreEventClass eventID:kAEReopenApplication
                    targetDescriptor:[NSAppleEventDescriptor descriptorWithProcessIdentifier:getpid()]
                    returnID:kAutoGenerateReturnID transactionID:kAnyTransactionID];
                NSError *error = nil;
                [event sendEventWithOptions:NSAppleEventSendNoReply timeout:1 error:&error];
                if (error) { fprintf(stderr, "reopen Apple event failed: %s\n", error.description.UTF8String); abort(); }
            }
            else if([action isEqual:@"minimize"] || [action isEqual:@"fullscreen"])
                [(NSButton *)find_id(strip, [@"window-" stringByAppendingString:action]) performClick:nil];
        }
        NSRect frame=window.frame;
        BOOL painted=page.layer.contents != nil;
        char executable[PROC_PIDPATHINFO_MAXSIZE] = {0};
        proc_pidpath(getpid(), executable, sizeof executable);
        const char *firstImage = _dyld_get_image_name(0);
        NSDictionary *report=@{@"pid":@(getpid()), @"visible":@(window.visible && window.alphaValue>0),
            @"active":@(NSApp.active), @"minimized":@(window.miniaturized),
            @"fullscreen":@((window.styleMask & NSWindowStyleMaskFullScreen) != 0),
            @"policy":@(NSApp.activationPolicy),
            @"title":window.title ?: @"", @"address":address.stringValue ?: @"", @"painted":@(painted),
            @"address_focused":@(address.currentEditor && window.firstResponder == address.currentEditor),
            @"executable":@(executable), @"first_image":firstImage ? @(firstImage) : @"",
            @"frame":@[@(frame.origin.x),@(frame.origin.y),@(frame.size.width),@(frame.size.height)]};
        NSData *data=[NSJSONSerialization dataWithJSONObject:report options:0 error:nil];
        [data writeToFile:[prefix stringByAppendingString:@".json"] atomically:YES];
        break;
    }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,50*NSEC_PER_MSEC),dispatch_get_main_queue(),^{poll();});
}
// The strip's highlighted tab, from UI2's accessibility value, or -1.
static NSInteger highlighted_tab(NSWindow *window) {
    NSView *strip = find_id(window.contentView, @"tab-strip");
    for (NSInteger i = 0; strip && i < 64; i++) {
        NSView *tab = find_id(strip, [NSString stringWithFormat:@"tab-%ld", (long)i]);
        if (!tab) break;
        if ([[tab accessibilityValue] isEqual:@"selected"]) return i;
    }
    return -1;
}
// What the strip highlights at the moment a tab window is ordered in or out:
// a window must never appear with, or keep showing, another tab's selection.
static IMP original_order_front, original_order_out;
static void record_order(NSWindow *window, NSString *kind) {
    if (!find_id(window.contentView, @"tab-strip")) return;
    NSString *path = [[@(getenv("VOX_TAB_PROBE_DIR")) stringByAppendingPathComponent:@(getpid()).stringValue]
        stringByAppendingString:@".orders"];
    FILE *file = fopen(path.fileSystemRepresentation, "a");
    if (!file) return;
    fprintf(file, "%llu %s %ld\n", (unsigned long long)clock_gettime_nsec_np(CLOCK_UPTIME_RAW), kind.UTF8String,
        (long)highlighted_tab(window));
    fclose(file);
}
static void probe_order_front(NSWindow *self, SEL command, id sender) {
    record_order(self, @"front");
    ((void (*)(id, SEL, id))original_order_front)(self, command, sender);
}
static void probe_order_out(NSWindow *self, SEL command, id sender) {
    if (self.visible) record_order(self, @"out");
    ((void (*)(id, SEL, id))original_order_out)(self, command, sender);
}

// Record activation and key-window changes with CLOCK_UPTIME_RAW times (the
// tab-switch sampler's clock), so a switch can be checked for an interval in
// which no tab process is the active application.
static void record_event(NSString *event) {
    NSString *directory = @(getenv("VOX_TAB_PROBE_DIR"));
    NSString *path = [[directory stringByAppendingPathComponent:@(getpid()).stringValue]
        stringByAppendingString:@".events"];
    FILE *file = fopen(path.fileSystemRepresentation, "a");
    if (!file) return;
    fprintf(file, "%llu %s\n", (unsigned long long)clock_gettime_nsec_np(CLOCK_UPTIME_RAW), event.UTF8String);
    fclose(file);
}
__attribute__((constructor)) static void install(void) {
    if(!getenv("VOX_TAB_PROBE_DIR"))return;
    original_order_front = method_setImplementation(class_getInstanceMethod(NSWindow.class,
        @selector(makeKeyAndOrderFront:)), (IMP)probe_order_front);
    original_order_out = method_setImplementation(class_getInstanceMethod(NSWindow.class,
        @selector(orderOut:)), (IMP)probe_order_out);
    dispatch_async(dispatch_get_main_queue(),^{
        NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
        for (NSString *name in @[NSApplicationDidBecomeActiveNotification, NSApplicationDidResignActiveNotification,
                                 NSWindowDidEnterFullScreenNotification, NSWindowDidExitFullScreenNotification,
                                 NSWindowDidBecomeKeyNotification, NSWindowDidResignKeyNotification]) {
            [center addObserverForName:name object:nil queue:nil usingBlock:^(NSNotification *note) {
                (void)note;
                record_event(name);
            }];
        }
        poll();
    });
}
