#include <dlfcn.h>
#include <stdint.h>
#ifdef __APPLE__
#include <mach-o/dyld.h>
#endif

extern int64_t vox_js_heap_root_ranges(void);

/* Loads frameworks that pull in many others; returns how many images came. */
static int vox_js_heap_roots_test_load(void) {
#ifdef __APPLE__
    uint32_t before = _dyld_image_count();
    static const char *names[] = {"QuickLookUI", "PhotosUI", "MapKit", "Intents", "WebKit", "AVKit", "Quartz"};
    for (unsigned index = 0; index < sizeof(names) / sizeof(*names); index++) {
        char path[256];
        snprintf(path, sizeof(path), "/System/Library/Frameworks/%s.framework/%s", names[index], names[index]);
        dlopen(path, RTLD_NOW);
    }
    return (int)(_dyld_image_count() - before);
#else
    return 0;
#endif
}

static void *vox_js_heap_roots_test_value;
static void vox_js_heap_roots_test_keep(void *value) { vox_js_heap_roots_test_value = value; }
static void *vox_js_heap_roots_test_kept(void) { return vox_js_heap_roots_test_value; }
