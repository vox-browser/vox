module encoding

import encoding.hex
import json2
import libjs
import os

pub struct TextDecoderUtf16ResetSourceStep {
pub:
	input_hex string
	last      bool
	ok        bool
	units     []u16
}

pub struct TextDecoderUtf16ResetSourceCase {
pub:
	remove_bom bool
	fatal      bool
	steps      []TextDecoderUtf16ResetSourceStep
}

fn test_source_nonstreaming_error_resets_before_return_and_matches_real_utf16_bridge_units() {
	cases := json2.decode[[]TextDecoderUtf16ResetSourceCase](os.read_file('${os.dir(@DIR)}/encoding/fixtures/text_decoder_utf16_reset.json')!)!
	assert cases.len == 16
	for item in cases {
		decoder := TextDecoder.construct('utf-8', TextDecoderOptions{ fatal: item.fatal, ignore_bom: !item.remove_bom })!
		for step in item.steps {
			input := hex.decode(step.input_hex)!
			if value := decoder.decode(input, TextDecodeOptions{ stream: !step.last }) {
				assert step.ok
				owned_units := libjs.utf16_string_from_utf8_without_validation(value)
				assert owned_units.code_units() == step.units
			} else {
				assert !step.ok && err.msg() == 'TypeError: Decoding failed'
			}
			if step.last {
				assert decoder.utf8_decoder_.life_cycle == if item.remove_bom {
					Utf8DecoderLifeCycle.at_utf8_start
				} else {
					Utf8DecoderLifeCycle.converting
				}
				assert decoder.utf8_decoder_.variant.code_point == 0
				assert decoder.utf8_decoder_.variant.bytes_seen == 0 && decoder.utf8_decoder_.variant.bytes_needed == 0
				assert decoder.utf8_decoder_.variant.lower_boundary == 0x80 && decoder.utf8_decoder_.variant.upper_boundary == 0xbf
			}
		}
	}
}

// Encoding spec 7d2e3e08: when a streaming decode() throws, the next call
// starts with a new decoder, so the consumed BOM state is forgotten.
fn test_fatal_streaming_error_resets_decoder_and_bom_state() {
	decoder := TextDecoder.construct('utf-8', TextDecoderOptions{ fatal: true })!
	assert decoder.decode([u8(0xef), 0xbb, 0xbf, `A`], TextDecodeOptions{ stream: true })! == 'A'
	if _ := decoder.decode([u8(0xff)], TextDecodeOptions{ stream: true }) {
		assert false
	} else {
		assert err.msg() == 'TypeError: Decoding failed'
	}
	assert decoder.utf8_decoder_.life_cycle == .at_utf8_start
	assert decoder.decode([u8(0xef), 0xbb, 0xbf, `B`], TextDecodeOptions{ stream: true })! == 'B'
	assert decoder.decode(none, TextDecodeOptions{})! == ''
	assert decoder.utf8_decoder_.life_cycle == .at_utf8_start
	assert decoder.decode([u8(0xef), 0xbb, 0xbf, `C`], TextDecodeOptions{})! == 'C'
}

// WPT encoding/textdecoder-mistakes.any.js, "EUC-JP JIS0212 state after a
// fatal streaming error": the ASCII byte pushed back by the failed call is
// dropped with the reset, so the next call decodes from a fresh state.
fn test_fatal_streaming_error_resets_euc_jp_jis0212_state() {
	decoder := TextDecoder.construct('euc-jp', TextDecoderOptions{ fatal: true })!
	if _ := decoder.decode([u8(0x8f), 0xa2, 0x20], TextDecodeOptions{ stream: true }) {
		assert false
	} else {
		assert err.msg() == 'TypeError: Decoding failed'
	}
	assert decoder.decode([u8(0xa1), 0xa1], TextDecodeOptions{})! == '\u3000'
}
