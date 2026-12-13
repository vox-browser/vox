/* libcurl TLS policy, shared by native Fetch and cancellable resource workers. */
#ifndef VOX_CURL_TLS_H
#define VOX_CURL_TLS_H
#include <string.h>
#ifdef _WIN32
#include <windows.h>
#else
#include <dlfcn.h>
#endif

/* Intersect in browser preference order. In particular, never enable a suite
 * that the host OpenSSL configuration has disabled. */
static void vox_curl_filter_enabled_ciphers(const char *const *preferred, size_t preferred_count,
    const char *const *enabled, size_t enabled_count, char *output, size_t capacity) {
    size_t used = 0;
    if (!capacity) return;
    output[0] = 0;
    for (size_t i = 0; i < preferred_count; ++i) {
        int found = 0;
        for (size_t j = 0; j < enabled_count; ++j)
            if (enabled[j] && !strcmp(preferred[i], enabled[j])) { found = 1; break; }
        if (!found) continue;
        size_t length = strlen(preferred[i]);
        if (length + (used != 0) >= capacity - used) continue;
        if (used) output[used++] = ':';
        memcpy(output + used, preferred[i], length + 1);
        used += length;
    }
}

VOX_NATIVE_STATE char vox_curl_tls13_ciphers[256];
VOX_NATIVE_STATE char vox_curl_tls12_ciphers[1024];
VOX_NATIVE_STATE int vox_curl_tls_https_proxy;
VOX_NATIVE_STATE pthread_once_t vox_curl_tls_once VOX_NATIVE_STATE_INIT(PTHREAD_ONCE_INIT);

static void vox_curl_initialize_tls_policy(void) {
    const curl_version_info_data *version = vox_curl_api()->version_info(CURLVERSION_NOW);
    if (!version || !version->ssl_version || strncmp(version->ssl_version, "OpenSSL/", 8)) return;
    /* Resolve the OpenSSL already used by curl. Do not load another OpenSSL
     * into a process that uses SecureTransport, GnuTLS, LibreSSL or Schannel. */
#ifdef _WIN32
    HMODULE ssl = NULL, crypto = NULL;
    const char *ssl_names[] = {"libssl-3-x64.dll", "libssl-3.dll", "libssl-1_1-x64.dll", "libssl-1_1.dll"};
    const char *crypto_names[] = {"libcrypto-3-x64.dll", "libcrypto-3.dll", "libcrypto-1_1-x64.dll", "libcrypto-1_1.dll"};
    for (size_t i = 0; i < 4; ++i) {
        ssl = GetModuleHandleA(ssl_names[i]);
        crypto = GetModuleHandleA(crypto_names[i]);
        if (ssl && crypto) break;
    }
    if (!ssl || !crypto) return;
#define VOX_TLS_SSL_SYMBOL(name) ((void (*)(void))GetProcAddress(ssl, name))
#define VOX_TLS_CRYPTO_SYMBOL(name) ((void (*)(void))GetProcAddress(crypto, name))
#else
#define VOX_TLS_SSL_SYMBOL(name) dlsym(RTLD_DEFAULT, name)
#define VOX_TLS_CRYPTO_SYMBOL(name) dlsym(RTLD_DEFAULT, name)
#endif
    const void *(*client_method)(void) = (const void *(*)(void))VOX_TLS_SSL_SYMBOL("TLS_client_method");
    void *(*context_new)(const void *) = (void *(*)(const void *))VOX_TLS_SSL_SYMBOL("SSL_CTX_new");
    void (*context_free)(void *) = (void (*)(void *))VOX_TLS_SSL_SYMBOL("SSL_CTX_free");
    const void *(*context_ciphers)(const void *) = (const void *(*)(const void *))VOX_TLS_SSL_SYMBOL("SSL_CTX_get_ciphers");
    const char *(*cipher_name)(const void *) = (const char *(*)(const void *))VOX_TLS_SSL_SYMBOL("SSL_CIPHER_get_name");
    int (*stack_num)(const void *) = (int (*)(const void *))VOX_TLS_CRYPTO_SYMBOL("OPENSSL_sk_num");
    const void *(*stack_value)(const void *, int) = (const void *(*)(const void *, int))VOX_TLS_CRYPTO_SYMBOL("OPENSSL_sk_value");
    const char *(*openssl_version)(int) = (const char *(*)(int))VOX_TLS_CRYPTO_SYMBOL("OpenSSL_version");
#undef VOX_TLS_SSL_SYMBOL
#undef VOX_TLS_CRYPTO_SYMBOL
    if (!client_method || !context_new || !context_free || !context_ciphers || !cipher_name
        || !stack_num || !stack_value || !openssl_version) return;
    /* A process can have more than one OpenSSL loaded. Only inspect a context
     * when the resolved implementation matches curl's reported version. */
    const char *loaded_version = openssl_version(0);
    const char *curl_version = version->ssl_version + 8;
    size_t version_length = strcspn(curl_version, " ");
    if (!loaded_version || strncmp(loaded_version, "OpenSSL ", 8)
        || strncmp(loaded_version + 8, curl_version, version_length)
        || (loaded_version[8 + version_length] && loaded_version[8 + version_length] != ' ')) return;
    void *context = context_new(client_method());
    if (!context) return;
    const void *ciphers = context_ciphers(context);
    int count = ciphers ? stack_num(ciphers) : 0;
    if (count <= 0 || count > 4096) { context_free(context); return; }
    const char **enabled = (const char **)malloc((size_t)count * sizeof(*enabled));
    if (!enabled) { context_free(context); return; }
    for (int i = 0; i < count; ++i) enabled[i] = cipher_name(stack_value(ciphers, i));
    const char *tls13[] = {"TLS_AES_128_GCM_SHA256", "TLS_AES_256_GCM_SHA384", "TLS_CHACHA20_POLY1305_SHA256"};
    const char *tls12[] = {
        "ECDHE-ECDSA-AES128-GCM-SHA256", "ECDHE-RSA-AES128-GCM-SHA256",
        "ECDHE-ECDSA-AES256-GCM-SHA384", "ECDHE-RSA-AES256-GCM-SHA384",
        "ECDHE-ECDSA-CHACHA20-POLY1305", "ECDHE-RSA-CHACHA20-POLY1305",
        "ECDHE-RSA-AES128-SHA", "ECDHE-RSA-AES256-SHA",
        "AES128-GCM-SHA256", "AES256-GCM-SHA384", "AES128-SHA", "AES256-SHA"
    };
    vox_curl_filter_enabled_ciphers(tls13, sizeof(tls13) / sizeof(*tls13), enabled, (size_t)count,
        vox_curl_tls13_ciphers, sizeof(vox_curl_tls13_ciphers));
    vox_curl_filter_enabled_ciphers(tls12, sizeof(tls12) / sizeof(*tls12), enabled, (size_t)count,
        vox_curl_tls12_ciphers, sizeof(vox_curl_tls12_ciphers));
    free(enabled);
    context_free(context);
    vox_curl_tls_https_proxy = (version->features & CURL_VERSION_HTTPS_PROXY) != 0;
}

static CURLcode vox_curl_configure_tls_handshake(void *handle) {
    pthread_once(&vox_curl_tls_once, vox_curl_initialize_tls_policy);
    const VoxCurlApi *api = vox_curl_api();
    CURLcode result;
    /* An empty intersection leaves the host defaults in place. */
#if LIBCURL_VERSION_NUM >= 0x073d00
    if (vox_curl_tls13_ciphers[0]) {
        result = api->easy_setopt(handle, CURLOPT_TLS13_CIPHERS, vox_curl_tls13_ciphers);
        if (result != CURLE_OK) return result;
        if (vox_curl_tls_https_proxy) {
            result = api->easy_setopt(handle, CURLOPT_PROXY_TLS13_CIPHERS, vox_curl_tls13_ciphers);
            if (result != CURLE_OK) return result;
        }
    }
#endif
    if (vox_curl_tls12_ciphers[0]) {
        result = api->easy_setopt(handle, CURLOPT_SSL_CIPHER_LIST, vox_curl_tls12_ciphers);
        if (result != CURLE_OK) return result;
#if LIBCURL_VERSION_NUM >= 0x073400
        if (vox_curl_tls_https_proxy) {
            result = api->easy_setopt(handle, CURLOPT_PROXY_SSL_CIPHER_LIST, vox_curl_tls12_ciphers);
            if (result != CURLE_OK) return result;
        }
#endif
    }
    return CURLE_OK;
}
#endif
