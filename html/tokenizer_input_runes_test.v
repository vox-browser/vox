module html

fn test_large_tokenizer_input_matches_scalar_decoding_across_boundaries() {
	prefix := 'a\u0000b<'.repeat(1024)
	for suffix in ['\r\n\t', 'λ→😀\ufeff', '文'.repeat(4096),
		[u8(0xed), 0xa0, 0x80, 0xc0, 0x80, 0x80, 0xf0, 0x90].bytestr()] {
		for text in [prefix + suffix, suffix + prefix, prefix + suffix + prefix] {
			tokenizer := HTMLTokenizer.new(text)
			assert tokenizer.decoded_input == tokenizer.source.runes()
		}
	}
}
