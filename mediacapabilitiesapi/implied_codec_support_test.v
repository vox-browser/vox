module mediacapabilitiesapi

fn test_implied_file_codecs_are_exact_without_a_codecs_parameter() {
	for content_type in ['audio/flac', 'audio/aac'] {
		configuration := MediaDecodingConfiguration{
			MediaConfiguration: MediaConfiguration{
				audio: AudioConfiguration{content_type: content_type}
			}
			type_: .file
		}
		assert configuration.is_valid_media_decoding_configuration()
		assert create_a_media_capabilities_decoding_info(configuration).supported
	}
	assert file_decoding_capabilities('audio/flac; codecs="flac"') == none
	assert file_decoding_capabilities('audio/aac; codecs="mp4a.40.2"') == none
	assert file_decoding_capabilities('audio/mpeg; codecs="mp3"') != none
	assert file_decoding_capabilities('audio/mp4; codecs="mp4a.40.2"') != none
}
