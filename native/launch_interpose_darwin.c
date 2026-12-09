/* libVoxLaunch.dylib: launch-time interposing for the macOS browser.
 *
 * dyld applies an image's __interpose tuples only when the image is loaded at
 * launch, so this library sits beside the executable, which links it with
 * -needed-l (it exports nothing the browser calls) as a weak dylib (the build
 * runs the executable before the bundle holds the library). Tuples in the
 * executable itself and dyld_dynamic_interpose() do not reach calls made
 * inside the shared cache, such as AppKit's.
 *
 * -[NSApplication init] calls TCCAccessLaunchDisclosurePromptIfNeeded(), a
 * synchronous XPC to tccd, which forwards a disclosure check for the bundle
 * identifier to the system tccd. For org.ladybirdbrowser.vox that answer
 * took 45-60 ms, about 42 ms of it in the system tccd's LaunchServices
 * lookup, and blocked every launch before the first window; a fresh bundle
 * identifier answers in about 2 ms. The function returns nothing and tccd
 * presents any prompt itself, so the browser makes the same call on a
 * background queue and lets AppKit continue. VOX_RETAIN_SYNC_TCC_LAUNCH_
 * DISCLOSURE=1 calls it synchronously as before.
 *
 * The TCC symbol is weak and resolved by dynamic lookup: where macOS lacks
 * it, the replacee is null and dyld ignores the tuple. Calls from this image
 * are never interposed, so the deferred call reaches TCC. */
#include <dispatch/dispatch.h>
#include <stdatomic.h>
#include <stdlib.h>
#include <string.h>

extern void TCCAccessLaunchDisclosurePromptIfNeeded(void) __attribute__((weak_import));

static atomic_int vox_launch_disclosures_deferred;
static atomic_int vox_launch_disclosures_completed;

static void vox_launch_disclosure_prompt_if_needed(void)
{
    const char *retain = getenv("VOX_RETAIN_SYNC_TCC_LAUNCH_DISCLOSURE");
    if (retain && strcmp(retain, "1") == 0) {
        TCCAccessLaunchDisclosurePromptIfNeeded();
        return;
    }
    atomic_fetch_add(&vox_launch_disclosures_deferred, 1);
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        TCCAccessLaunchDisclosurePromptIfNeeded();
        atomic_fetch_add(&vox_launch_disclosures_completed, 1);
    });
}

__attribute__((used)) static struct {
    const void *replacement;
    const void *replacee;
} vox_launch_interposers[] __attribute__((section("__DATA,__interpose"))) = {
    {(const void *)vox_launch_disclosure_prompt_if_needed,
        (const void *)TCCAccessLaunchDisclosurePromptIfNeeded},
};

/* Diagnostics for tests: AppKit calls answered on a background queue, and
 * how many of those deferred TCC calls have returned. */
__attribute__((visibility("default"))) int vox_launch_deferred_disclosures(void)
{
    return atomic_load(&vox_launch_disclosures_deferred);
}

__attribute__((visibility("default"))) int vox_launch_completed_disclosures(void)
{
    return atomic_load(&vox_launch_disclosures_completed);
}
