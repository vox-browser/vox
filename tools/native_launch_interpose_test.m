// Probe for tools/test_native_launch_interpose.py: creates NSApplication in an
// app bundle that links libVoxLaunch.dylib, then reports whether AppKit's TCC
// launch-disclosure call was deferred and whether the deferred call returned.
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
        printf("deferred=%d completed=%d\n", deferred(), completed());
    }
    return 0;
}
