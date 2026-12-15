#ifndef VOX_BROWSERJS_SOURCE_STRING_DARWIN_H
#define VOX_BROWSERJS_SOURCE_STRING_DARWIN_H

#include <JavaScriptCore/JavaScript.h>
#ifdef __APPLE__
#include <CoreFoundation/CoreFoundation.h>
#include <JavaScriptCore/JSStringRefCF.h>
#endif
#include <limits.h>
#include <stdint.h>
#include <string.h>

#define VOX_BROWSERJS_SHORT_ASCII_BYTES 1024

static JSStringRef vox_browserjs_source_utf8_string(const unsigned char *bytes,
    size_t length)
{
#ifdef __APPLE__
    // The old zero-unit constructor creates JSC's distinct null-string form.
    // CF also strips an initial UTF-8 BOM, unlike the existing rune decoder.
    if (length == 0 || length > LONG_MAX
        || (length >= 3 && bytes[0] == 0xef && bytes[1] == 0xbb && bytes[2] == 0xbf))
        return NULL;
    // Short ASCII without NUL, such as most binding replies, skips the
    // CFString that every host call otherwise created and freed (its release
    // can madvise). JavaScriptCore stores ASCII as the same 8-bit string.
    if (length < VOX_BROWSERJS_SHORT_ASCII_BYTES) {
        char terminated[VOX_BROWSERJS_SHORT_ASCII_BYTES];
        size_t index = 0;
        // Binding replies can be unaligned slices. Copy only complete words,
        // rejecting high bits and any zero byte (which borrows on subtract).
        const uint64_t high = UINT64_C(0x8080808080808080);
        for (; index + sizeof(uint64_t) <= length; index += sizeof(uint64_t)) {
            uint64_t word;
            memcpy(&word, bytes + index, sizeof(word));
            if ((word | (word - UINT64_C(0x0101010101010101))) & high)
                break;
            memcpy(terminated + index, &word, sizeof(word));
        }
        for (; index < length; ++index) {
            unsigned char byte = bytes[index];
            if (byte == 0 || byte >= 0x80)
                break;
            terminated[index] = (char)byte;
        }
        if (index == length) {
            terminated[length] = 0;
            return JSStringCreateWithUTF8CString(terminated);
        }
    }
    // Explicit length preserves embedded NULs. CF rejects malformed UTF-8,
    // leaving its existing decoding behavior to the V fallback.
    CFStringRef text = CFStringCreateWithBytes(kCFAllocatorDefault, bytes,
        (CFIndex)length, kCFStringEncodingUTF8, false);
    if (!text)
        return NULL;
    JSStringRef result = JSStringCreateWithCFString(text);
    CFRelease(text);
    return result;
#else
    // js_source_string retains the length-aware UTF-16 conversion on Linux.
    (void)bytes; (void)length;
    return NULL;
#endif
}

#endif
