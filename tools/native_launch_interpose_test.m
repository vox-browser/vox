// Probe for tools/test_native_launch_interpose.py: creates NSApplication in an
// app bundle that links libVoxLaunch.dylib, then reports whether AppKit's TCC
// launch-disclosure call was deferred and whether the deferred call returned,
// and whether the run loop's App Nap policies were applied on the queue.
#import <AppKit/AppKit.h>
#include <dlfcn.h>
#include <stdio.h>
#include <unistd.h>

int main(void)
{
    @autoreleasepool {
        [NSApplication sharedApplication];
        int (*deferred)(void) = dlsym(RTLD_DEFAULT, "vox_launch_deferred_disclosures");
        int (*completed)(void) = dlsym(RTLD_DEFAULT, "vox_launch_completed_disclosures");
        if (!deferred || !completed) {
            // A weak load: the application still starts without the library.
            puts("library=missing");
            return 0;
        }
        // The deferred call is an XPC round trip to tccd.
        for (int attempt = 0; attempt < 500 && completed() < deferred(); ++attempt) usleep(10000);
        int (*policies)(void) = dlsym(RTLD_DEFAULT, "vox_launch_deferred_app_nap_policies");
        int (*applied)(void) = dlsym(RTLD_DEFAULT, "vox_launch_applied_app_nap_policies");
        if (!policies || !applied) {
            puts("app_nap=missing");
            return 0;
        }
        // CoreFoundation applies the policy from the main queue once the run
        // loop runs. The control applies it synchronously and queues nothing.
        for (int attempt = 0; attempt < 500 && (policies() == 0 || applied() < policies())
             && (attempt < 100 || policies() > 0); ++attempt) {
            [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.01]];
        }
        const char *app_nap = policies() == 0 ? "synchronous" : applied() == policies() ? "deferred" : "pending";
        printf("deferred=%d completed=%d app_nap=%s\n", deferred(), completed(), app_nap);
    }
    return 0;
}
