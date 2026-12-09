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
 * Both symbols are weak and resolved by dynamic lookup: where macOS lacks
 * one, its replacee is null and dyld ignores that tuple. Calls from this
 * image are never interposed, so the deferred calls reach the system.
 *
 * When the run loop starts, CoreFoundation applies the process's App Nap
 * policy with rbs_acquire_appnap_assertion(), a synchronous XPC to
 * runningboardd that it looks up with dlsym() (dyld interposes that lookup
 * too). For Vox the first call took 6-13 ms of the main thread before the
 * first window, against 0.6 ms in a minimal application; later calls with an
 * unchanged policy return without a round trip. The caller only logs a
 * nonzero status, and RunningBoardServices keeps the assertion itself. The
 * browser copies the 64-byte policy and applies each one in order on a
 * serial queue. VOX_RETAIN_SYNC_APP_NAP_ASSERTION=1 applies it synchronously. */
#include <dispatch/dispatch.h>
#include <stdatomic.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

extern void TCCAccessLaunchDisclosurePromptIfNeeded(void) __attribute__((weak_import));
extern int rbs_acquire_appnap_assertion(int task, int kind, const void *policy, int words)
    __attribute__((weak_import));

static atomic_int vox_launch_disclosures_deferred;
static atomic_int vox_launch_disclosures_completed;
static atomic_int vox_launch_app_nap_policies_deferred;
static atomic_int vox_launch_app_nap_policies_applied;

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

// RunningBoardServices accepts this kind and size: 16 words of policy.
enum { vox_app_nap_policy_kind = 3, vox_app_nap_policy_words = 16 };

static int vox_launch_acquire_app_nap_assertion(int task, int kind, const void *policy, int words)
{
    const char *retain = getenv("VOX_RETAIN_SYNC_APP_NAP_ASSERTION");
    if ((retain && strcmp(retain, "1") == 0) || kind != vox_app_nap_policy_kind
        || words != vox_app_nap_policy_words || !policy) {
        return rbs_acquire_appnap_assertion(task, kind, policy, words);
    }
    static dispatch_queue_t queue;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        queue = dispatch_queue_create("org.ladybirdbrowser.vox.app-nap-policy",
            dispatch_queue_attr_make_with_qos_class(DISPATCH_QUEUE_SERIAL, QOS_CLASS_USER_INITIATED, 0));
    });
    struct { uint32_t words[vox_app_nap_policy_words]; } copy;
    memcpy(&copy, policy, sizeof copy);
    atomic_fetch_add(&vox_launch_app_nap_policies_deferred, 1);
    dispatch_async(queue, ^{
        if (rbs_acquire_appnap_assertion(task, kind, &copy, words) == 0)
            atomic_fetch_add(&vox_launch_app_nap_policies_applied, 1);
    });
    return 0;
}

__attribute__((used)) static struct {
    const void *replacement;
    const void *replacee;
} vox_launch_interposers[] __attribute__((section("__DATA,__interpose"))) = {
    {(const void *)vox_launch_disclosure_prompt_if_needed,
        (const void *)TCCAccessLaunchDisclosurePromptIfNeeded},
    {(const void *)vox_launch_acquire_app_nap_assertion,
        (const void *)rbs_acquire_appnap_assertion},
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

/* App Nap policies queued for RunningBoardServices, and how many it accepted. */
__attribute__((visibility("default"))) int vox_launch_deferred_app_nap_policies(void)
{
    return atomic_load(&vox_launch_app_nap_policies_deferred);
}

__attribute__((visibility("default"))) int vox_launch_applied_app_nap_policies(void)
{
    return atomic_load(&vox_launch_app_nap_policies_applied);
}
