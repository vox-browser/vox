#ifndef VOX_BROWSERJS_JAVASCRIPT_CORE_PREPARSE_H
#define VOX_BROWSERJS_JAVASCRIPT_CORE_PREPARSE_H

// Parse fetched classic scripts on the fetch worker, for the main thread.
//
// JavaScriptCore parses a program and pre-parses every function body when it
// first evaluates a script. That parse ran on the main thread: YouTube's 11 MB
// bundle spent about 60 ms there before any statement ran. The parser records
// each function's extent in a cache that belongs to the script's source
// provider in its VM. A JSScript created from the text on another thread,
// under the VM's API lock, leaves that cache filled; evaluating the same JSScript
// on the main thread then skips the function bodies it already scanned.
//
// Entries are keyed by the exact text (two 64-bit hashes and its length) and
// the source URL. The main thread waits for a parse in progress instead of
// parsing the same text again, and a text it evaluated first is marked so a
// late worker skips it. JSScript is JavaScriptCore SPI: it is resolved at run
// time and used only with the system framework on macOS.

#include <JavaScriptCore/JavaScript.h>
#include <pthread.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#ifdef __APPLE__
#include <dlfcn.h>
#endif
#include "../platform/native_state.h"
#include "source_string_darwin.h"

typedef struct OpaqueJSScript *VoxJSScriptRef;
typedef VoxJSScriptRef (*VoxJSScriptCreateFromStringFn)(JSContextGroupRef, JSStringRef, int,
    JSStringRef, JSStringRef *, int *);
typedef JSValueRef (*VoxJSScriptEvaluateFn)(JSContextRef, VoxJSScriptRef, JSValueRef, JSValueRef *);
typedef void (*VoxJSScriptReleaseFn)(VoxJSScriptRef);

#define VOX_JSC_PREPARSE_SLOTS 24
// Parsed texts kept for the main thread, by total UTF-8 length.
#define VOX_JSC_PREPARSE_MAX_BYTES ((uint64_t)96 << 20)
// Unclaimed parses and evaluated markers expire, so a page that never runs a
// fetched script does not keep its source.
#define VOX_JSC_PREPARSE_MAX_AGE_NS ((uint64_t)60 * 1000000000ull)

enum { VOX_JSC_PREPARSE_FREE, VOX_JSC_PREPARSE_PARSING, VOX_JSC_PREPARSE_READY, VOX_JSC_PREPARSE_EVALUATED };

typedef struct {
    uint64_t h1, h2, length, url;
    JSContextGroupRef group;
    VoxJSScriptRef script;
    int state;
    uint64_t created;
} VoxJSCPreparseSlot;

VOX_NATIVE_STATE pthread_mutex_t vox_jsc_preparse_mutex VOX_NATIVE_STATE_INIT(PTHREAD_MUTEX_INITIALIZER);
VOX_NATIVE_STATE pthread_cond_t vox_jsc_preparse_cond VOX_NATIVE_STATE_INIT(PTHREAD_COND_INITIALIZER);
VOX_NATIVE_STATE VoxJSCPreparseSlot vox_jsc_preparse_slots[VOX_JSC_PREPARSE_SLOTS];
VOX_NATIVE_STATE JSContextGroupRef vox_jsc_preparse_group;
VOX_NATIVE_STATE VoxJSScriptCreateFromStringFn vox_jsc_preparse_create;
VOX_NATIVE_STATE VoxJSScriptEvaluateFn vox_jsc_preparse_evaluate;
VOX_NATIVE_STATE VoxJSScriptReleaseFn vox_jsc_preparse_release;
VOX_NATIVE_STATE uint64_t vox_jsc_preparse_counts[6];

static uint64_t vox_jsc_preparse_now(void)
{
    return clock_gettime_nsec_np(CLOCK_UPTIME_RAW);
}

// Called once on the thread that runs the document runtimes, with that
// thread's agent group retained (see vox_browserjs_retain_agent_group).
static int vox_jsc_preparse_enable(JSContextGroupRef group)
{
#ifdef __APPLE__
    if (!group)
        return 0;
    void *framework = dlopen("/System/Library/Frameworks/JavaScriptCore.framework/JavaScriptCore",
        RTLD_NOW | RTLD_NOLOAD);
    if (!framework)
        framework = RTLD_DEFAULT;
    VoxJSScriptCreateFromStringFn create = (VoxJSScriptCreateFromStringFn)dlsym(framework, "JSScriptCreateFromString");
    VoxJSScriptEvaluateFn evaluate = (VoxJSScriptEvaluateFn)dlsym(framework, "JSScriptEvaluate");
    VoxJSScriptReleaseFn release = (VoxJSScriptReleaseFn)dlsym(framework, "JSScriptRelease");
    if (!create || !evaluate || !release) {
        JSContextGroupRelease(group);
        return 0;
    }
    pthread_mutex_lock(&vox_jsc_preparse_mutex);
    if (vox_jsc_preparse_group) {
        pthread_mutex_unlock(&vox_jsc_preparse_mutex);
        JSContextGroupRelease(group);
        return 1;
    }
    vox_jsc_preparse_create = create;
    vox_jsc_preparse_evaluate = evaluate;
    vox_jsc_preparse_release = release;
    vox_jsc_preparse_group = group;
    pthread_mutex_unlock(&vox_jsc_preparse_mutex);
    return 1;
#else
    (void)group;
    return 0;
#endif
}

static int vox_jsc_preparse_enabled(void)
{
    return vox_jsc_preparse_group != NULL;
}

static VoxJSCPreparseSlot *vox_jsc_preparse_find(uint64_t h1, uint64_t h2, uint64_t length, uint64_t url)
{
    for (int index = 0; index < VOX_JSC_PREPARSE_SLOTS; index++) {
        VoxJSCPreparseSlot *slot = &vox_jsc_preparse_slots[index];
        if (slot->state != VOX_JSC_PREPARSE_FREE && slot->h1 == h1 && slot->h2 == h2
            && slot->length == length && slot->url == url)
            return slot;
    }
    return NULL;
}

// Frees expired slots and, when `need` is set, the oldest ready or evaluated
// one too. Ready scripts to release are returned through `released`; the
// caller releases them after unlocking (JSScriptRelease takes the API lock).
static VoxJSCPreparseSlot *vox_jsc_preparse_free_slot(uint64_t incoming, VoxJSScriptRef *released, int *released_count)
{
    uint64_t now = vox_jsc_preparse_now();
    uint64_t bytes = incoming;
    VoxJSCPreparseSlot *free_slot = NULL;
    for (int index = 0; index < VOX_JSC_PREPARSE_SLOTS; index++) {
        VoxJSCPreparseSlot *slot = &vox_jsc_preparse_slots[index];
        if (slot->state != VOX_JSC_PREPARSE_FREE && slot->state != VOX_JSC_PREPARSE_PARSING
            && now - slot->created > VOX_JSC_PREPARSE_MAX_AGE_NS) {
            if (slot->script)
                released[(*released_count)++] = slot->script;
            slot->script = NULL;
            slot->state = VOX_JSC_PREPARSE_FREE;
        }
        if (slot->state == VOX_JSC_PREPARSE_FREE) {
            if (!free_slot)
                free_slot = slot;
        } else if (slot->state != VOX_JSC_PREPARSE_EVALUATED) {
            bytes += slot->length;
        }
    }
    while (!free_slot || bytes > VOX_JSC_PREPARSE_MAX_BYTES) {
        VoxJSCPreparseSlot *oldest = NULL;
        for (int index = 0; index < VOX_JSC_PREPARSE_SLOTS; index++) {
            VoxJSCPreparseSlot *slot = &vox_jsc_preparse_slots[index];
            if ((slot->state == VOX_JSC_PREPARSE_READY || slot->state == VOX_JSC_PREPARSE_EVALUATED)
                && slot != free_slot && (!oldest || slot->created < oldest->created))
                oldest = slot;
        }
        if (!oldest)
            return bytes > VOX_JSC_PREPARSE_MAX_BYTES ? NULL : free_slot;
        if (oldest->state == VOX_JSC_PREPARSE_READY)
            bytes -= oldest->length;
        if (oldest->script)
            released[(*released_count)++] = oldest->script;
        oldest->script = NULL;
        oldest->state = VOX_JSC_PREPARSE_FREE;
        if (!free_slot)
            free_slot = oldest;
    }
    return free_slot;
}

static void vox_jsc_preparse_release_all(VoxJSScriptRef *released, int count)
{
    for (int index = 0; index < count; index++)
        vox_jsc_preparse_release(released[index]);
}

// Reserves the parse of a text, unless the same text and URL are already
// parsed, being parsed or evaluated. Workers reserve before they publish the
// response, so the main thread sees the parse in progress. Returns the slot
// number plus one, or 0.
static int vox_jsc_preparse_reserve(size_t length, uint64_t h1, uint64_t h2, uint64_t url_hash)
{
#ifdef __APPLE__
    if (!vox_jsc_preparse_enabled() || length == 0)
        return 0;
    VoxJSScriptRef released[VOX_JSC_PREPARSE_SLOTS + 1];
    int released_count = 0;
    pthread_mutex_lock(&vox_jsc_preparse_mutex);
    if (vox_jsc_preparse_find(h1, h2, length, url_hash)) {
        pthread_mutex_unlock(&vox_jsc_preparse_mutex);
        return 0;
    }
    VoxJSCPreparseSlot *slot = vox_jsc_preparse_free_slot(length, released, &released_count);
    if (slot) {
        slot->h1 = h1;
        slot->h2 = h2;
        slot->length = length;
        slot->url = url_hash;
        slot->group = vox_jsc_preparse_group;
        slot->script = NULL;
        slot->state = VOX_JSC_PREPARSE_PARSING;
        slot->created = vox_jsc_preparse_now();
    }
    pthread_mutex_unlock(&vox_jsc_preparse_mutex);
    vox_jsc_preparse_release_all(released, released_count);
    return slot ? (int)(slot - vox_jsc_preparse_slots) + 1 : 0;
#else
    (void)length; (void)h1; (void)h2; (void)url_hash;
    return 0;
#endif
}

static void vox_jsc_preparse_finish_slot(VoxJSCPreparseSlot *slot, VoxJSScriptRef script, int counted)
{
    pthread_mutex_lock(&vox_jsc_preparse_mutex);
    // A syntax error, an undecodable text or a cancelled reservation frees the
    // slot: the main thread then evaluates normally and reports any error.
    slot->script = script;
    slot->state = script ? VOX_JSC_PREPARSE_READY : VOX_JSC_PREPARSE_FREE;
    if (counted)
        vox_jsc_preparse_counts[script ? 0 : 1]++;
    pthread_cond_broadcast(&vox_jsc_preparse_cond);
    pthread_mutex_unlock(&vox_jsc_preparse_mutex);
}

// Releases a reservation that will not be parsed.
static void vox_jsc_preparse_cancel(int reservation)
{
    if (reservation < 1 || reservation > VOX_JSC_PREPARSE_SLOTS)
        return;
    vox_jsc_preparse_finish_slot(&vox_jsc_preparse_slots[reservation - 1], NULL, 0);
}

// Parses a reserved text (UTF-8) on the calling thread. Returns 1 when the
// main thread can use the result.
static int vox_jsc_preparse_parse(int reservation, const unsigned char *bytes, size_t length,
    const char *url, size_t url_length)
{
#ifdef __APPLE__
    if (reservation < 1 || reservation > VOX_JSC_PREPARSE_SLOTS)
        return 0;
    VoxJSCPreparseSlot *slot = &vox_jsc_preparse_slots[reservation - 1];
    VoxJSScriptRef script = NULL;
    // The main thread decodes source text with the same function, so both
    // sides see identical characters.
    JSStringRef source = bytes && length ? vox_browserjs_source_utf8_string(bytes, length) : NULL;
    char *terminated = (char *)malloc(url_length + 1);
    if (source && terminated) {
        memcpy(terminated, url, url_length);
        terminated[url_length] = 0;
        JSStringRef source_url = JSStringCreateWithUTF8CString(terminated);
        JSStringRef error = NULL;
        int error_line = 0;
        script = vox_jsc_preparse_create(slot->group, source_url, 1, source, &error, &error_line);
        if (error)
            JSStringRelease(error);
        JSStringRelease(source_url);
    }
    if (terminated)
        free(terminated);
    if (source)
        JSStringRelease(source);
    vox_jsc_preparse_finish_slot(slot, script, 1);
    return script != NULL;
#else
    (void)reservation; (void)bytes; (void)length; (void)url; (void)url_length;
    return 0;
#endif
}

// Reserves and parses on the calling worker. Returns 1 when it parsed.
static int vox_jsc_preparse_offer(const unsigned char *bytes, size_t length, const char *url,
    size_t url_length, uint64_t h1, uint64_t h2, uint64_t url_hash)
{
    int reservation = vox_jsc_preparse_reserve(length, h1, h2, url_hash);
    return reservation ? vox_jsc_preparse_parse(reservation, bytes, length, url, url_length) : 0;
}

// Whether a worker is parsing this text now. The script loader holds such a
// script back, as if still downloading, instead of waiting in evaluation.
static int vox_jsc_preparse_parsing(uint64_t h1, uint64_t h2, uint64_t length, uint64_t url_hash)
{
    if (!vox_jsc_preparse_enabled())
        return 0;
    pthread_mutex_lock(&vox_jsc_preparse_mutex);
    VoxJSCPreparseSlot *slot = vox_jsc_preparse_find(h1, h2, length, url_hash);
    int parsing = slot && slot->state == VOX_JSC_PREPARSE_PARSING;
    pthread_mutex_unlock(&vox_jsc_preparse_mutex);
    return parsing;
}

// The main thread's lookup before it evaluates a text. Waits up to `wait_ms`
// for a parse in progress. Returns the parsed script, which the caller
// evaluates once and releases, or NULL. Either way the text is marked as
// evaluated so no worker parses it later.
static VoxJSScriptRef vox_jsc_preparse_take(JSContextGroupRef group, uint64_t h1, uint64_t h2,
    uint64_t length, uint64_t url_hash, int wait_ms)
{
#ifdef __APPLE__
    if (!vox_jsc_preparse_enabled())
        return NULL;
    VoxJSScriptRef released[VOX_JSC_PREPARSE_SLOTS + 1];
    int released_count = 0;
    VoxJSScriptRef result = NULL;
    pthread_mutex_lock(&vox_jsc_preparse_mutex);
    VoxJSCPreparseSlot *slot = vox_jsc_preparse_find(h1, h2, length, url_hash);
    if (slot && slot->state == VOX_JSC_PREPARSE_PARSING) {
        vox_jsc_preparse_counts[2]++;
        struct timespec deadline;
        clock_gettime(CLOCK_REALTIME, &deadline);
        deadline.tv_sec += wait_ms / 1000;
        deadline.tv_nsec += (long)(wait_ms % 1000) * 1000000L;
        if (deadline.tv_nsec >= 1000000000L) {
            deadline.tv_sec++;
            deadline.tv_nsec -= 1000000000L;
        }
        while (slot->state == VOX_JSC_PREPARSE_PARSING && slot->h1 == h1 && slot->h2 == h2
            && slot->length == length && slot->url == url_hash) {
            if (pthread_cond_timedwait(&vox_jsc_preparse_cond, &vox_jsc_preparse_mutex, &deadline) != 0)
                break;
        }
        slot = vox_jsc_preparse_find(h1, h2, length, url_hash);
    }
    if (slot && slot->state == VOX_JSC_PREPARSE_READY && slot->group == group) {
        result = slot->script;
        slot->script = NULL;
        slot->state = VOX_JSC_PREPARSE_EVALUATED;
        slot->created = vox_jsc_preparse_now();
        vox_jsc_preparse_counts[3]++;
    } else if (!slot) {
        // Mark the text so a worker that has not started yet skips it.
        slot = vox_jsc_preparse_free_slot(0, released, &released_count);
        if (slot) {
            slot->h1 = h1;
            slot->h2 = h2;
            slot->length = length;
            slot->url = url_hash;
            slot->group = group;
            slot->script = NULL;
            slot->state = VOX_JSC_PREPARSE_EVALUATED;
            slot->created = vox_jsc_preparse_now();
        }
        vox_jsc_preparse_counts[4]++;
    } else {
        // Still parsing after the wait, or another VM's script.
        vox_jsc_preparse_counts[5]++;
    }
    pthread_mutex_unlock(&vox_jsc_preparse_mutex);
    vox_jsc_preparse_release_all(released, released_count);
    return result;
#else
    (void)group; (void)h1; (void)h2; (void)length; (void)url_hash; (void)wait_ms;
    return NULL;
#endif
}

static JSValueRef vox_jsc_preparse_evaluate_script(JSContextRef context, VoxJSScriptRef script,
    JSValueRef *exception)
{
    return vox_jsc_preparse_evaluate(context, script, NULL, exception);
}

static void vox_jsc_preparse_release_script(VoxJSScriptRef script)
{
    if (script)
        vox_jsc_preparse_release(script);
}

// parsed, failed, waited, used, missed, unusable
static uint64_t vox_jsc_preparse_count(int index)
{
    if (index < 0 || index >= 6)
        return 0;
    pthread_mutex_lock(&vox_jsc_preparse_mutex);
    uint64_t value = vox_jsc_preparse_counts[index];
    pthread_mutex_unlock(&vox_jsc_preparse_mutex);
    return value;
}

#endif
