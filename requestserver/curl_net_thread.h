/* A network thread for the main thread's shared curl pools (macOS).
 *
 * The main thread's curl transfers otherwise advance only between its tasks:
 * while a page runs scripts, handshakes, request bodies and responses wait
 * for the run loop. Here one thread per pool owns the multi handle and drives
 * every transfer with curl_multi_poll. Its header and data callbacks only copy
 * bytes into the transfer's event queue; completion records the status and
 * timings. The main thread drains the queues from a run-loop source and does
 * all Fetch work there. Add, remove and pause requests reach the thread as
 * commands, followed by curl_multi_wakeup. No code on this thread touches V
 * memory: the V request is only an opaque owner pointer.
 */
#ifndef VOX_REQUESTSERVER_CURL_NET_THREAD_H
#define VOX_REQUESTSERVER_CURL_NET_THREAD_H

/* CurlRequest also collects these fields directly on non-threaded platforms. */
typedef struct {
#ifdef _WIN32
    long long status, version, connects;
#else
    long status, version, connects;
#endif
    long long queue, lookup, connect, secure, pretransfer, starttransfer, total;
} VoxNetTimes;

#ifdef __APPLE__
#include "../platform/curl_api.h"
#include <CoreFoundation/CoreFoundation.h>
#include <pthread.h>
#include <string.h>

enum { VOX_NET_HEADER = 1, VOX_NET_DATA = 2, VOX_NET_DONE = 3 };
enum { VOX_NET_ADD = 1, VOX_NET_REMOVE = 2, VOX_NET_PAUSE = 4, VOX_NET_RESUME = 8 };

typedef struct VoxNetEvent {
    struct VoxNetEvent *next;
    int kind;
    int result;
    long status;
    size_t length;
    unsigned char bytes[];
} VoxNetEvent;

struct VoxNetEngine;
typedef struct VoxNetTransfer {
    struct VoxNetEngine *engine;
    void *easy;
    void *headers;
    void *owner;
    VoxNetEvent *head, *tail;
    struct VoxNetTransfer *ready_next;
    struct VoxNetTransfer *command_next;
    int ready, queued_command, commands;
    int added, removed;
    VoxNetTimes times;
} VoxNetTransfer;

typedef struct VoxNetEngine {
    void *multi;
    pthread_t thread;
    pthread_mutex_t mutex;
    VoxNetTransfer *commands;
    VoxNetTransfer *ready_head, *ready_tail;
    CFRunLoopRef loop;
    CFRunLoopSourceRef source;
    void (*deliver)(void *);
    void *owner;
    int stopping;
} VoxNetEngine;

static int vox_net_thread_available(void) {
    const VoxCurlApi *api = vox_curl_api();
    return api->multi_poll != NULL && api->multi_wakeup != NULL;
}

static void vox_net_signal(VoxNetEngine *engine) {
    CFRunLoopSourceSignal(engine->source);
    CFRunLoopWakeUp(engine->loop);
}

// Network thread: queue an event and wake the main thread when its ready
// list was empty. A removed transfer's events are dropped.
static void vox_net_push(VoxNetTransfer *transfer, int kind, const void *bytes, size_t length,
    long status, int result) {
    VoxNetEvent *event = malloc(sizeof(VoxNetEvent) + length);
    if (!event) abort();
    event->next = NULL;
    event->kind = kind;
    event->result = result;
    event->status = status;
    event->length = length;
    if (length) memcpy(event->bytes, bytes, length);
    VoxNetEngine *engine = transfer->engine;
    pthread_mutex_lock(&engine->mutex);
    if (transfer->removed) {
        pthread_mutex_unlock(&engine->mutex);
        free(event);
        return;
    }
    if (transfer->tail) transfer->tail->next = event; else transfer->head = event;
    transfer->tail = event;
    bool signal = false;
    if (!transfer->ready) {
        transfer->ready = 1;
        transfer->ready_next = NULL;
        signal = engine->ready_head == NULL;
        if (engine->ready_tail) engine->ready_tail->ready_next = transfer; else engine->ready_head = transfer;
        engine->ready_tail = transfer;
    }
    pthread_mutex_unlock(&engine->mutex);
    if (signal) vox_net_signal(engine);
}

static size_t vox_net_header(char *buffer, size_t size, size_t count, void *context) {
    VoxNetTransfer *transfer = context;
    size_t length = size * count;
    long status = 0;
    vox_curl_api()->easy_getinfo(transfer->easy, CURLINFO_RESPONSE_CODE, &status);
    vox_net_push(transfer, VOX_NET_HEADER, buffer, length, status, 0);
    return length;
}

static size_t vox_net_data(char *buffer, size_t size, size_t count, void *context) {
    VoxNetTransfer *transfer = context;
    size_t length = size * count;
    long status = 0;
    vox_curl_api()->easy_getinfo(transfer->easy, CURLINFO_RESPONSE_CODE, &status);
    vox_net_push(transfer, VOX_NET_DATA, buffer, length, status, 0);
    return length;
}

static void vox_net_record_times(VoxNetTransfer *transfer) {
    const VoxCurlApi *api = vox_curl_api();
    void *easy = transfer->easy;
    VoxNetTimes *times = &transfer->times;
    api->easy_getinfo(easy, CURLINFO_RESPONSE_CODE, &times->status);
    api->easy_getinfo(easy, CURLINFO_HTTP_VERSION, &times->version);
    api->easy_getinfo(easy, CURLINFO_NUM_CONNECTS, &times->connects);
    curl_off_t value;
#define VOX_NET_TIME(field, option) value = 0; api->easy_getinfo(easy, option, &value); times->field = value;
#if LIBCURL_VERSION_NUM >= 0x080600
    VOX_NET_TIME(queue, CURLINFO_QUEUE_TIME_T)
#endif
    VOX_NET_TIME(lookup, CURLINFO_NAMELOOKUP_TIME_T)
    VOX_NET_TIME(connect, CURLINFO_CONNECT_TIME_T)
    VOX_NET_TIME(secure, CURLINFO_APPCONNECT_TIME_T)
    VOX_NET_TIME(pretransfer, CURLINFO_PRETRANSFER_TIME_T)
    VOX_NET_TIME(starttransfer, CURLINFO_STARTTRANSFER_TIME_T)
    VOX_NET_TIME(total, CURLINFO_TOTAL_TIME_T)
#undef VOX_NET_TIME
}

static void vox_net_free_events(VoxNetEvent *event) {
    while (event) { VoxNetEvent *next = event->next; free(event); event = next; }
}

static void *vox_net_thread_main(void *context) {
    VoxNetEngine *engine = context;
    const VoxCurlApi *api = vox_curl_api();
    for (;;) {
        pthread_mutex_lock(&engine->mutex);
        VoxNetTransfer *commands = engine->commands;
        engine->commands = NULL;
        int stopping = engine->stopping;
        pthread_mutex_unlock(&engine->mutex);
        while (commands) {
            VoxNetTransfer *transfer = commands;
            pthread_mutex_lock(&engine->mutex);
            commands = transfer->command_next;
            int pending = transfer->commands;
            transfer->commands = 0;
            transfer->queued_command = 0;
            pthread_mutex_unlock(&engine->mutex);
            if (pending & VOX_NET_REMOVE) {
                if (transfer->added) api->multi_remove_handle(engine->multi, transfer->easy);
                api->easy_cleanup(transfer->easy);
                if (transfer->headers) api->slist_free_all(transfer->headers);
                vox_net_free_events(transfer->head);
                free(transfer);
                continue;
            }
            if ((pending & VOX_NET_ADD) && !transfer->added) {
                api->multi_add_handle(engine->multi, transfer->easy);
                transfer->added = 1;
            }
            if (pending & VOX_NET_PAUSE) api->easy_pause(transfer->easy, CURLPAUSE_RECV);
            if (pending & VOX_NET_RESUME) api->easy_pause(transfer->easy, CURLPAUSE_CONT);
        }
        if (stopping) break;
        int running = 0;
        api->multi_perform(engine->multi, &running);
        int remaining;
        CURLMsg *message;
        while ((message = api->multi_info_read(engine->multi, &remaining))) {
            if (message->msg != CURLMSG_DONE) continue;
            VoxNetTransfer *transfer = NULL;
            api->easy_getinfo(message->easy_handle, CURLINFO_PRIVATE, &transfer);
            int result = message->data.result;
            vox_net_record_times(transfer);
            api->multi_remove_handle(engine->multi, transfer->easy);
            transfer->added = 0;
            vox_net_push(transfer, VOX_NET_DONE, NULL, 0, transfer->times.status, result);
        }
        int descriptors = 0;
        api->multi_poll(engine->multi, NULL, 0, 1000, &descriptors);
    }
    return NULL;
}

static void vox_net_source_perform(void *context) {
    VoxNetEngine *engine = context;
    engine->deliver(engine->owner);
}

// Main thread: a pool's engine, delivering to `deliver(owner)` on this
// thread's run loop. Returns NULL when this libcurl lacks multi_poll.
static void *vox_net_engine_create(void *owner, void (*deliver)(void *), long total_connections,
    long host_connections) {
    if (!vox_net_thread_available()) return NULL;
    const VoxCurlApi *api = vox_curl_api();
    VoxNetEngine *engine = calloc(1, sizeof(*engine));
    if (!engine) abort();
    engine->multi = api->multi_init();
    if (!engine->multi) { free(engine); return NULL; }
    api->multi_setopt(engine->multi, CURLMOPT_MAX_TOTAL_CONNECTIONS, total_connections);
    api->multi_setopt(engine->multi, CURLMOPT_MAX_HOST_CONNECTIONS, host_connections);
    pthread_mutex_init(&engine->mutex, NULL);
    engine->owner = owner;
    engine->deliver = deliver;
    engine->loop = (CFRunLoopRef)CFRetain(CFRunLoopGetCurrent());
    CFRunLoopSourceContext context = { 0, engine, NULL, NULL, NULL, NULL, NULL, NULL, NULL,
        vox_net_source_perform };
    engine->source = CFRunLoopSourceCreate(NULL, 0, &context);
    CFRunLoopAddSource(engine->loop, engine->source, kCFRunLoopCommonModes);
    if (pthread_create(&engine->thread, NULL, vox_net_thread_main, engine) != 0) abort();
    return engine;
}

static void vox_net_command(VoxNetTransfer *transfer, int command) {
    VoxNetEngine *engine = transfer->engine;
    pthread_mutex_lock(&engine->mutex);
    if (command == VOX_NET_PAUSE) transfer->commands &= ~VOX_NET_RESUME;
    if (command == VOX_NET_RESUME) transfer->commands &= ~VOX_NET_PAUSE;
    transfer->commands |= command;
    if (!transfer->queued_command) {
        transfer->queued_command = 1;
        transfer->command_next = engine->commands;
        engine->commands = transfer;
    }
    pthread_mutex_unlock(&engine->mutex);
    vox_curl_api()->multi_wakeup(engine->multi);
}

// Main thread: a transfer of a configured easy handle. It owns the handle and
// the header list from here; `owner` is returned with its events.
static void *vox_net_transfer_create(void *value, void *easy, void *headers, void *owner) {
    VoxNetTransfer *transfer = calloc(1, sizeof(*transfer));
    if (!transfer) abort();
    transfer->engine = value;
    transfer->easy = easy;
    transfer->headers = headers;
    transfer->owner = owner;
    const VoxCurlApi *api = vox_curl_api();
    api->easy_setopt(easy, CURLOPT_PRIVATE, transfer);
    api->easy_setopt(easy, CURLOPT_HEADERFUNCTION, vox_net_header);
    api->easy_setopt(easy, CURLOPT_HEADERDATA, transfer);
    api->easy_setopt(easy, CURLOPT_WRITEFUNCTION, vox_net_data);
    api->easy_setopt(easy, CURLOPT_WRITEDATA, transfer);
    return transfer;
}

static void vox_net_transfer_add(void *transfer) { vox_net_command(transfer, VOX_NET_ADD); }
static void vox_net_transfer_pause(void *transfer, int paused) {
    vox_net_command(transfer, paused ? VOX_NET_PAUSE : VOX_NET_RESUME);
}

// Main thread: stop a transfer and release it. Its queued events are dropped;
// the caller must not use the transfer afterwards.
static void vox_net_transfer_remove(void *value) {
    VoxNetTransfer *transfer = value;
    VoxNetEngine *engine = transfer->engine;
    pthread_mutex_lock(&engine->mutex);
    transfer->removed = 1;
    if (transfer->ready) {
        VoxNetTransfer **link = &engine->ready_head;
        VoxNetTransfer *previous = NULL;
        while (*link && *link != transfer) { previous = *link; link = &(*link)->ready_next; }
        if (*link) {
            *link = transfer->ready_next;
            if (engine->ready_tail == transfer) engine->ready_tail = previous;
        }
        transfer->ready = 0;
    }
    VoxNetEvent *events = transfer->head;
    transfer->head = transfer->tail = NULL;
    pthread_mutex_unlock(&engine->mutex);
    vox_net_free_events(events);
    vox_net_command(transfer, VOX_NET_REMOVE);
}

// Main thread: the next transfer with events, or NULL. Its events are
// detached into *events, oldest first; free each with vox_net_event_free.
static void *vox_net_next_ready(void *value, void **events, void **owner) {
    VoxNetEngine *engine = value;
    pthread_mutex_lock(&engine->mutex);
    VoxNetTransfer *transfer = engine->ready_head;
    if (transfer) {
        engine->ready_head = transfer->ready_next;
        if (!engine->ready_head) engine->ready_tail = NULL;
        transfer->ready = 0;
        *events = transfer->head;
        *owner = transfer->owner;
        transfer->head = transfer->tail = NULL;
    }
    pthread_mutex_unlock(&engine->mutex);
    return transfer;
}

static void *vox_net_event_next(void *event) { return ((VoxNetEvent *)event)->next; }
static int vox_net_event_kind(void *event) { return ((VoxNetEvent *)event)->kind; }
static int vox_net_event_result(void *event) { return ((VoxNetEvent *)event)->result; }
static long vox_net_event_status(void *event) { return ((VoxNetEvent *)event)->status; }
static void *vox_net_event_bytes(void *event) { return ((VoxNetEvent *)event)->bytes; }
static long vox_net_event_length(void *event) { return (long)((VoxNetEvent *)event)->length; }
static void vox_net_event_free(void *event) { free(event); }
// Valid on the main thread once the transfer's VOX_NET_DONE event arrived.
static VoxNetTimes *vox_net_transfer_times(void *transfer) { return &((VoxNetTransfer *)transfer)->times; }

// Main thread: stop the thread after every transfer has been removed.
static void vox_net_engine_close(void *value) {
    VoxNetEngine *engine = value;
    pthread_mutex_lock(&engine->mutex);
    engine->stopping = 1;
    pthread_mutex_unlock(&engine->mutex);
    vox_curl_api()->multi_wakeup(engine->multi);
    pthread_join(engine->thread, NULL);
    // A transfer removed just before the thread stopped is still queued.
    VoxNetTransfer *transfer = engine->commands;
    while (transfer) {
        VoxNetTransfer *next = transfer->command_next;
        if (transfer->commands & VOX_NET_REMOVE) {
            const VoxCurlApi *api = vox_curl_api();
            if (transfer->added) api->multi_remove_handle(engine->multi, transfer->easy);
            api->easy_cleanup(transfer->easy);
            if (transfer->headers) api->slist_free_all(transfer->headers);
            vox_net_free_events(transfer->head);
            free(transfer);
        }
        transfer = next;
    }
    vox_curl_api()->multi_cleanup(engine->multi);
    CFRunLoopSourceInvalidate(engine->source);
    CFRelease(engine->source);
    CFRelease(engine->loop);
    pthread_mutex_destroy(&engine->mutex);
    free(engine);
}
#endif
#endif
