// The embedding browser owns persistent responses; Fetch retains policy and
// task delivery. This is a cache lookup boundary, not a second network client.
@[has_globals]
module requestserver

import fetch
import http

pub type NativeResponseCacheProvider = fn (&fetch.Request) ?&fetch.Response

__global native_response_cache_provider_ ?NativeResponseCacheProvider = ?NativeResponseCacheProvider(none)

pub fn install_native_response_cache_provider(provider ?NativeResponseCacheProvider) {
	native_response_cache_provider_ = provider
}

// The embedder decides at response-header time whether a completed transfer
// may be persisted, returning its cache key; RequestServer then retains the
// body until completion and hands it back with the measured request and
// response times. The body is borrowed for the duration of the call.
pub type NativeResponseCacheKey = fn (&fetch.Request, u16, &http.HeaderList, i64, i64) ?string

pub type NativeResponseCacheStore = fn (string, &fetch.Request, u16, &http.HeaderList, []u8, i64, i64)

pub struct NativeResponseCacheWriter {
pub:
	key   NativeResponseCacheKey  @[required]
	store NativeResponseCacheStore @[required]
}

__global native_response_cache_writer_ ?NativeResponseCacheWriter = ?NativeResponseCacheWriter(none)

pub fn install_native_response_cache_writer(writer ?NativeResponseCacheWriter) {
	native_response_cache_writer_ = writer
}
