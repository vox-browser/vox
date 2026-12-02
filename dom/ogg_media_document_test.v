module dom

fn ogg_media_document_host(document &Document) &Element {
	body := document.body() or { panic('media document has no body') }
	host := unsafe { &Node(body) }.first_child() or { panic('media document has no host element') }
	return host.as_element() or { panic('media host is not an element') }
}

// application/ogg is an audio-or-video MIME type that may contain video.
// Loading it used to reach VERIFY_NOT_REACHED; it now opens in a <video>.
fn test_application_ogg_loads_as_a_video_media_document() {
	params := &NavigationParams{
		response_url:       URL{
			value: 'https://media.test/clip.ogg'
		}
		response_mime_type: 'application/ogg'
	}
	mut document := load_media_document(params, mime_type_from_essence('application/ogg'))!
	defer { document.finalize() }
	host := ogg_media_document_host(document)
	assert host.local_name() == 'video'
	assert host.get_attribute_value('src') == 'https://media.test/clip.ogg'
	assert host.has_attribute('autoplay')
	assert host.has_attribute('controls')
}

// The navigation loader dispatches application/ogg to the media document path.
fn test_load_document_opens_application_ogg_as_media() {
	params := &NavigationParams{
		response_url:       URL{
			value: 'https://media.test/stream.ogg'
		}
		response_mime_type: 'application/ogg'
	}
	mut document := load_document(params, 'OggS\x00\x02'.bytes()) or {
		panic('application/ogg did not load')
	}
	defer { document.finalize() }
	assert ogg_media_document_host(document).local_name() == 'video'
}

fn test_audio_and_video_mime_types_keep_their_media_elements() {
	for essence, expected in {
		'video/mp4':  'video'
		'audio/mpeg': 'audio'
	} {
		params := &NavigationParams{
			response_url:       URL{
				value: 'https://media.test/clip'
			}
			response_mime_type: essence
		}
		mut document := load_media_document(params, mime_type_from_essence(essence))!
		assert ogg_media_document_host(document).local_name() == expected
		document.finalize()
	}
}
