module html

import dom

fn event_source_reconnect_source() !&EventSource {
	return EventSource.construct_impl('https://example.test/events', dom.url_about_blank(),
		EventSourceInit{})!
}

// A CR is a complete line ending even when it ends the chunk: a blank line
// made of CR CR dispatches without waiting for the next chunk. A following LF
// is then the second half of CRLF and does not end another line.
fn test_event_source_dispatches_at_a_trailing_cr_and_joins_split_crlf() {
	mut source := event_source_reconnect_source()!
	source.announce_the_connection()
	source.feed('data: one\r\r')
	first := source.last_message_event() or { panic('CR CR did not dispatch') }
	assert first.data().to_string_value() == 'one'

	source.feed('data: two\r')
	source.feed('\ndata: three\r')
	source.feed('\n\r')
	second := source.last_message_event() or { panic('split CRLF did not dispatch') }
	assert voidptr(second) != voidptr(first)
	assert second.data().to_string_value() == 'two\nthree'
}

// The id field is buffered until a blank line dispatches the event. EOF is
// not a line break, so an incomplete event and its ID are discarded.
fn test_event_source_commits_ids_only_when_an_event_is_dispatched() {
	mut source := event_source_reconnect_source()!
	source.announce_the_connection()
	source.feed('id: 1\ndata: pending\n')
	assert source.last_event_id() == ''
	assert source.last_message_event() == none
	source.end_of_body(false)
	assert source.last_event_id() == ''
	assert 'Last-Event-ID' !in source.request().headers

	source.announce_the_connection()
	source.feed('id: 2\n\n')
	// An ID-only block updates the reconnection ID without a message.
	assert source.last_event_id() == '2'
	assert source.last_message_event() == none
	source.feed('data: tail')
	source.end_of_body(false)
	assert source.request().headers['Last-Event-ID'] == '2'
}

// An unterminated final line is dropped at EOF rather than being processed.
fn test_event_source_discards_an_unterminated_final_id_line() {
	mut source := event_source_reconnect_source()!
	source.announce_the_connection()
	source.feed('id: 3\n\nid: 4')
	source.end_of_body(false)
	assert source.last_event_id() == '3'
	assert source.request().headers['Last-Event-ID'] == '3'
}

// Resetting the ID to empty must remove the header that an earlier
// reconnection put on the reused request.
fn test_event_source_reconnect_removes_a_stale_last_event_id_header() {
	mut source := event_source_reconnect_source()!
	source.announce_the_connection()
	source.feed('id: 7\n\n')
	source.end_of_body(false)
	assert source.request().headers['Last-Event-ID'] == '7'

	source.announce_the_connection()
	source.feed('id\n\n')
	assert source.last_event_id() == ''
	source.end_of_body(false)
	assert source.reconnect_pending()
	assert 'Last-Event-ID' !in source.request().headers
}

// Messages use the origin of the response URL after redirects and are
// trusted events.
fn test_event_source_messages_use_the_final_response_origin_and_are_trusted() {
	mut source := event_source_reconnect_source()!
	source.receive_response(EventSourceResponse{
		status:       200
		content_type: 'text/event-stream'
		body:         'data: moved\n\n'
		final_url:    dom.URL{
			value: 'https://redirected.example/stream'
		}
	})
	event := source.last_message_event() or { panic('redirected stream did not dispatch') }
	assert event.data().to_string_value() == 'moved'
	assert event.origin() == 'https://redirected.example'
	assert event.is_trusted()

	mut direct := event_source_reconnect_source()!
	direct.receive_response(EventSourceResponse{
		status:       200
		content_type: 'text/event-stream'
		body:         'data: same\n\n'
	})
	direct_event := direct.last_message_event() or { panic('direct stream did not dispatch') }
	assert direct_event.origin() == 'https://example.test'
	assert direct_event.is_trusted()
}
