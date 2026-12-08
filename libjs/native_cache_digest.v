module libjs

import crypto.sha256
import os

const native_cache_stack_key_digest = os.getenv('VOX_LIBJS_NATIVE_CACHE_STACK_KEY_DIGEST') != '0'
const native_cache_key_digest_limit = 512
const native_cache_hex_digits = '0123456789abcdef'

$if test {
	__global native_cache_digests_disabled bool
	pub fn set_native_cache_digests_for_testing(enabled bool) {
		native_cache_digests_disabled = !enabled
	}
}

fn use_native_cache_digests() bool {
	$if macos {
		$if test { if native_cache_digests_disabled { return false } }
		return true
	}
	return false
}

// CommonCrypto takes a 32-bit byte count. Larger inputs and other platforms
// retain the portable SHA-256 implementation. Both produce the same digest.
fn native_cache_digest_string(text string) string {
	$if macos {
		if use_native_cache_digests() && u64(text.len) <= 0xffffffff {
			mut digest := [32]u8{}
			C.CC_SHA256(text.str, u32(text.len), &digest[0])
			return digest[..].hex()
		}
	}
	return sha256.hexhash(text)
}

fn native_cache_digest_bytes(bytes []u8) string {
	$if macos {
		if use_native_cache_digests() && u64(bytes.len) <= 0xffffffff {
			mut digest := [32]u8{}
			C.CC_SHA256(bytes.data, u32(bytes.len), &digest[0])
			return digest[..].hex()
		}
	}
	return sha256.sum(bytes).hex()
}

// Disk keys hash four colon-terminated fields followed by the lowercase hex
// digest of the encoded bytecode. Preserve that input and keep its temporary
// assembly on the stack when the complete input fits the small buffer.
fn native_cache_disk_key_digest(abi string, source string, filename string, scope string, bytecode []u8) string {
	$if macos {
		length := abi.len + source.len + filename.len + scope.len + 4 + 64
		if native_cache_stack_key_digest && use_native_cache_digests()
			&& length <= native_cache_key_digest_limit && u64(bytecode.len) <= 0xffffffff {
			mut digest := [32]u8{}
			unsafe {
				C.CC_SHA256(bytecode.data, u32(bytecode.len), &digest[0])
				mut input := &u8(C.alloca(uint(length)))
				mut output := input
				for field in [abi, source, filename, scope]! {
					if field.len != 0 {
						C.memcpy(output, field.str, uint(field.len))
						output += field.len
					}
					*output = `:`
					output++
				}
				alphabet := native_cache_hex_digits.str
				for i in 0 .. digest.len {
					value := digest[i]
					output[2 * i] = alphabet[value >> 4]
					output[2 * i + 1] = alphabet[value & 15]
				}
				C.CC_SHA256(input, u32(length), &digest[0])
			}
			return digest[..].hex()
		}
	}
	return native_cache_digest_string(abi + ':' + source + ':' + filename + ':' + scope + ':' +
		native_cache_digest_bytes(bytecode))
}
