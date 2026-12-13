#ifndef VOX_BROWSER_CANCELLABLE_TRANSPORT_H
#define VOX_BROWSER_CANCELLABLE_TRANSPORT_H
#include "../platform/curl_api.h"
#include "request_scope.h"
#include <stdlib.h>
#include <string.h>

typedef struct {
    unsigned char *data;
    size_t len;
    size_t capacity;
} VoxResourceBody;

// Resource workers retain their V arenas for the published response. Grow the
// temporary body on the native heap so only the completed string stays there.
static bool vox_resource_body_append(VoxResourceBody *body, const void *bytes,
        size_t length, size_t limit) {
    if (!length) return true;
    if (length > limit - body->len) return false;
    size_t needed = body->len + length;
    if (needed > body->capacity) {
        size_t capacity = body->capacity > limit / 2 ? limit : body->capacity * 2;
        if (capacity < needed) capacity = needed;
        unsigned char *data = realloc(body->data, capacity);
        if (!data) return false;
        body->data = data;
        body->capacity = capacity;
    }
    memcpy(body->data + body->len, bytes, length);
    body->len = needed;
    return true;
}

typedef struct {
    long request_protocol;
} VoxResourceTransfer;

// CURLINFO_HTTP_VERSION can still be zero if the peer never sent response
// headers. libcurl's outbound header record identifies the request version
// after negotiation, including on an already pooled connection. Consume it
// privately: enabling this callback must never print request headers/cookies.
static int vox_resource_curl_debug(CURL *easy, curl_infotype type, char *data,
        size_t length, void *owner) {
    (void)easy;
    if (type != CURLINFO_HEADER_OUT || length < 4 || memcmp(data, "GET ", 4)) return 0;
    const char *end = memchr(data, '\n', length);
    if (!end) return 0;
    size_t line_length = end - data;
    if (line_length && data[line_length - 1] == '\r') --line_length;
    VoxResourceTransfer *transfer = owner;
    if (line_length >= 7 && !memcmp(data + line_length - 7, " HTTP/2", 7)) {
        transfer->request_protocol = CURL_HTTP_VERSION_2_0;
    } else if (line_length >= 9 && !memcmp(data + line_length - 9, " HTTP/1.1", 9)) {
        transfer->request_protocol = CURL_HTTP_VERSION_1_1;
    }
    return 0;
}

// VOX_RETAIN_COARSE_RESOURCE_CURL_WAIT=1 waits 10 ms whenever libcurl has
// no descriptor, as before, instead of until its next timer.
static bool vox_resource_retains_coarse_wait(void) {
    const char *value = getenv("VOX_RETAIN_COARSE_RESOURCE_CURL_WAIT");
    return value && strcmp(value, "1") == 0;
}

// A worker reuses its multi handle's connection cache for its subsequent jobs.
// Windows pthread destructors run under the DLL loader lock. curl cleanup can
// join a resolver thread, whose DLL initialization needs that lock, so Windows
// transfers own and release their handles before returning to the caller.
#ifndef _WIN32
// No native event-loop callback or translated DOM/Fetch object crosses threads.
VOX_NATIVE_STATE pthread_key_t vox_resource_curl_worker_key;
VOX_NATIVE_STATE pthread_once_t vox_resource_curl_worker_once VOX_NATIVE_STATE_INIT(PTHREAD_ONCE_INIT);
static void vox_resource_curl_worker_destroy(void *multi) {
    if (multi) vox_curl_api()->multi_cleanup(multi);
}
static void vox_resource_curl_worker_initialize(void) {
    if (pthread_key_create(&vox_resource_curl_worker_key, vox_resource_curl_worker_destroy)) abort();
}
static void *vox_resource_curl_worker(void) {
    pthread_once(&vox_resource_curl_worker_once, vox_resource_curl_worker_initialize);
    void *multi = pthread_getspecific(vox_resource_curl_worker_key);
    if (!multi) {
        multi = vox_curl_api()->multi_init();
        if (!multi) return NULL;
        // Bound each worker's idle connections too. Active transfers are
        // governed by the shared resource service's permit, not this cache.
        if (vox_curl_api()->multi_setopt(multi, CURLMOPT_MAXCONNECTS, 6L) != CURLM_OK
            || pthread_setspecific(vox_resource_curl_worker_key, multi)) {
            vox_curl_api()->multi_cleanup(multi);
            return NULL;
        }
    }
    return multi;
}
#endif

// Script fetches each have a short-lived worker. Keep their connection
// caches with the loader instead of throwing away the proxy tunnel on exit.
// libcurl still matches each request against the connection and TLS options.
static void vox_script_multi_destroy(void *multi) {
    vox_curl_api()->multi_cleanup(multi);
}
static void vox_enable_script_pool(void *value) {
    ((VoxResourceScope *)value)->destroy_idle = vox_script_multi_destroy;
}
static void *vox_script_multi_take(VoxResourceScope *scope) {
    pthread_mutex_lock(&scope->mutex);
    void *multi = scope->idle_count ? scope->idle[--scope->idle_count] : NULL;
    pthread_mutex_unlock(&scope->mutex);
    if (multi) return multi;
    multi = vox_curl_api()->multi_init();
    if (multi && vox_curl_api()->multi_setopt(multi, CURLMOPT_MAXCONNECTS, 1L) != CURLM_OK) {
        vox_script_multi_destroy(multi);
        return NULL;
    }
    return multi;
}
static void vox_script_multi_return(VoxResourceScope *scope, void *multi) {
    pthread_mutex_lock(&scope->mutex);
    if (!vox_resource_scope_cancelled(scope)
        && scope->idle_count < sizeof(scope->idle) / sizeof(scope->idle[0])) {
        scope->idle[scope->idle_count++] = multi;
        multi = NULL;
    }
    pthread_mutex_unlock(&scope->mutex);
    if (multi) vox_script_multi_destroy(multi);
}

static int vox_resource_curl_fetch(const char *url, const char *proxy,
        const char *ca_bundle, const char *user_agent, void *headers,
        void *owner, void *scope,
        size_t (*receive_header)(void *, size_t, size_t, void *),
        size_t (*receive_body)(void *, size_t, size_t, void *), char *error_buffer,
        bool enable_http2, int *protocol, bool *tls_connect_timed_out) {
    *protocol = 0;
    *tls_connect_timed_out = false;
    if (vox_resource_scope_cancelled(scope)) return CURLE_ABORTED_BY_CALLBACK;
    CURLcode result = vox_curl_global_init(CURL_GLOBAL_ALL);
    if (result != CURLE_OK) return result;
    const VoxCurlApi *api = vox_curl_api();
    bool pooled = ((VoxResourceScope *)scope)->destroy_idle != NULL;
#ifdef _WIN32
    void *multi = pooled ? vox_script_multi_take(scope) : api->multi_init();
#else
    void *multi = pooled ? vox_script_multi_take(scope) : vox_resource_curl_worker();
#endif
    void *easy = api->easy_init();
    if (!multi || !easy) {
        if (easy) api->easy_cleanup(easy);
#ifdef _WIN32
        if (multi) api->multi_cleanup(multi);
#else
        if (pooled && multi) api->multi_cleanup(multi);
#endif
        return CURLE_OUT_OF_MEMORY;
    }
    bool attached = false;
    VoxResourceTransfer transfer = {0};
#define VOX_RESOURCE_OPTION(option, value) \
    do { result = api->easy_setopt(easy, option, value); if (result != CURLE_OK) goto done; } while (0)
    VOX_RESOURCE_OPTION(CURLOPT_URL, url);
    VOX_RESOURCE_OPTION(CURLOPT_PROXY, proxy);
    // Proxy selection (including bypasses) has already been made by V.
    VOX_RESOURCE_OPTION(CURLOPT_NOPROXY, "");
    VOX_RESOURCE_OPTION(CURLOPT_USERAGENT, user_agent);
    VOX_RESOURCE_OPTION(CURLOPT_HTTPHEADER, headers);
    // Multi I/O is cancellable between polls. A libcurl built with a
    // synchronous resolver can still block inside DNS; use its threaded or
    // c-ares resolver for cancellation during name resolution as well.
    VOX_RESOURCE_OPTION(CURLOPT_NOSIGNAL, 1L);
    VOX_RESOURCE_OPTION(CURLOPT_FOLLOWLOCATION, 0L);
    VOX_RESOURCE_OPTION(CURLOPT_SSL_VERIFYPEER, 1L);
    VOX_RESOURCE_OPTION(CURLOPT_SSL_VERIFYHOST, 2L);
    result = vox_curl_server_trust(easy, ca_bundle);
    if (result != CURLE_OK) goto done;
    VOX_RESOURCE_OPTION(CURLOPT_ACCEPT_ENCODING, "");
    VOX_RESOURCE_OPTION(CURLOPT_HTTP_VERSION, enable_http2
        ? (long)CURL_HTTP_VERSION_2TLS : (long)CURL_HTTP_VERSION_1_1);
    VOX_RESOURCE_OPTION(CURLOPT_CONNECTTIMEOUT_MS, 10000L);
    VOX_RESOURCE_OPTION(CURLOPT_LOW_SPEED_LIMIT, 1L);
    VOX_RESOURCE_OPTION(CURLOPT_LOW_SPEED_TIME, 10L);
    VOX_RESOURCE_OPTION(CURLOPT_SUPPRESS_CONNECT_HEADERS, 1L);
    VOX_RESOURCE_OPTION(CURLOPT_ERRORBUFFER, error_buffer);
    VOX_RESOURCE_OPTION(CURLOPT_DEBUGFUNCTION, vox_resource_curl_debug);
    VOX_RESOURCE_OPTION(CURLOPT_DEBUGDATA, &transfer);
    VOX_RESOURCE_OPTION(CURLOPT_VERBOSE, 1L);
    VOX_RESOURCE_OPTION(CURLOPT_HEADERFUNCTION, receive_header);
    VOX_RESOURCE_OPTION(CURLOPT_HEADERDATA, owner);
    VOX_RESOURCE_OPTION(CURLOPT_WRITEFUNCTION, receive_body);
    VOX_RESOURCE_OPTION(CURLOPT_WRITEDATA, owner);
#undef VOX_RESOURCE_OPTION
    if (api->multi_add_handle(multi, easy) != CURLM_OK) { result = CURLE_FAILED_INIT; goto done; }
    attached = true;
    for (;;) {
        // Remove the easy handle on its owning worker even if an origin has
        // stopped sending headers/body. A body-progress callback alone cannot
        // cancel that state. No slot is released before removal and cleanup.
        if (vox_resource_scope_cancelled(scope)) { result = CURLE_ABORTED_BY_CALLBACK; break; }
        int running = 0;
        if (api->multi_perform(multi, &running) != CURLM_OK) { result = CURLE_RECV_ERROR; break; }
        int remaining;
        CURLMsg *message;
        bool complete = false;
        while ((message = api->multi_info_read(multi, &remaining))) {
            if (message->msg == CURLMSG_DONE && message->easy_handle == easy) {
                result = message->data.result;
                complete = true;
            }
        }
        if (complete) break;
        if (!running) { result = CURLE_RECV_ERROR; break; }
        int ready = 0;
        if (api->multi_wait(multi, NULL, 0, 25, &ready) != CURLM_OK) { result = CURLE_RECV_ERROR; break; }
        // Some resolver/backoff states have no descriptor. multi_wait then
        // returns immediately; wait on cancellation instead of busy-spinning,
        // but only until libcurl's next timer. A whole 10 ms here delayed the
        // connect phase of every request (SOCKS proxy connects took 11 ms
        // against 0.2 ms in the curl tool).
        if (!ready) {
            long next = -1;
            if (api->multi_timeout(multi, &next) != CURLM_OK || next < 0 || next > 10) next = 10;
            if (vox_resource_retains_coarse_wait()) next = 10;
            if (next > 0) vox_resource_scope_wait(scope, next * 1000000LL);
        }
    }
done:
    {
        long version = 0;
        api->easy_getinfo(easy, CURLINFO_HTTP_VERSION, &version);
        *protocol = (int)(version ? version : transfer.request_protocol);
        if (result == CURLE_OPERATION_TIMEDOUT && *protocol == 0) {
            // A connected socket with no completed TLS handshake never sent
            // the GET. DNS and TCP timeouts have no connect timestamp.
            *tls_connect_timed_out = vox_curl_time(easy, CURLINFO_CONNECT_TIME_T) > 0
                && vox_curl_time(easy, CURLINFO_APPCONNECT_TIME_T) == 0;
        }
    }
    bool detached = !attached || api->multi_remove_handle(multi, easy) == CURLM_OK;
    api->easy_cleanup(easy);
    if (pooled) {
        if (detached && result == CURLE_OK) vox_script_multi_return(scope, multi);
        else api->multi_cleanup(multi);
    }
#ifdef _WIN32
    else api->multi_cleanup(multi);
#endif
    return result;
}
#endif
