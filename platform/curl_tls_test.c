/* cc -Iplatform platform/curl_tls_test.c -lcurl -ldl -lpthread */
#include "curl_api.h"
#include <assert.h>
#include <stdio.h>
int main(void) {
    const char *preferred[] = {"ECDHE-RSA-AES128-GCM-SHA256", "AES128-SHA", "AES256-SHA"};
    const char *enabled[] = {"AES256-SHA", "DHE-RSA-AES128-SHA", "ECDHE-RSA-AES128-GCM-SHA256"};
    char output[128];
    vox_curl_filter_enabled_ciphers(preferred, 3, enabled, 3, output, sizeof(output));
    assert(!strcmp(output, "ECDHE-RSA-AES128-GCM-SHA256:AES256-SHA"));
    vox_curl_filter_enabled_ciphers(preferred, 3, NULL, 0, output, sizeof(output));
    assert(!output[0]);
    assert(vox_curl_global_init(CURL_GLOBAL_ALL) == CURLE_OK);
    void *handle = vox_curl_easy_init();
    assert(handle);
    assert(vox_curl_configure_tls_handshake(handle) == CURLE_OK);
    const curl_version_info_data *version = vox_curl_api()->version_info(CURLVERSION_NOW);
    if (version->ssl_version && !strncmp(version->ssl_version, "OpenSSL/", 8)) {
        assert(vox_curl_tls13_ciphers[0]);
        assert(vox_curl_tls12_ciphers[0]);
        assert(!strstr(vox_curl_tls12_ciphers, ":DHE-"));
        assert(strncmp(vox_curl_tls12_ciphers, "DHE-", 4));
        printf("OpenSSL TLS 1.3: %s\nOpenSSL TLS 1.2: %s\n", vox_curl_tls13_ciphers, vox_curl_tls12_ciphers);
    }
    vox_curl_easy_cleanup(handle);
    puts("cipher filtering and native handle configuration passed");
    return 0;
}
