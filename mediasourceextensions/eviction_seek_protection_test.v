module mediasourceextensions

fn eviction_boundary_demuxer(start int) &TrackBufferDemuxer {
	mut demuxer := TrackBufferDemuxer.create(WebMTrackInfo{number: 1, type_: .video})
	for i in 0 .. 4 {
		demuxer.add_coded_frame(DemuxedCodedFrame{track_number: 1, timestamp: f64(start + i),
			duration: 1, is_keyframe: i == 0 || i == 3, data: [u8(i)]})
	}
	// Model a parser reset: no append operation still protects the last run.
	demuxer.last_appended_decode_timestamp_ = none
	return demuxer
}

fn test_eviction_passes_stop_on_their_side_of_playback() {
	future := eviction_boundary_demuxer(10)
	assert future.earliest_evictable_frame_timestamp(0) == none
	assert future.latest_evictable_frame_timestamp(0)? == 13
	past := eviction_boundary_demuxer(0)
	assert past.latest_evictable_frame_timestamp(10) == none
	assert past.earliest_evictable_frame_timestamp(10)? == 0
}

fn test_eviction_protects_a_seek_keyframe_before_any_reader_exists() {
	mut demuxer := eviction_boundary_demuxer(0)
	assert demuxer.cursor_presentation_timestamp_ == none
	assert demuxer.earliest_evictable_frame_timestamp(2.5) == none
	assert demuxer.cursor_presentation_timestamp_ == none
	assert demuxer.coded_frame_count() == 4
	demuxer.seek_to_most_recent_keyframe(2.5)!
	assert demuxer.next_frame()!.timestamp == 0
}

fn test_eviction_protects_seek_keyframe_even_after_reader_passes_it() {
	mut demuxer := eviction_boundary_demuxer(0)
	demuxer.seek_to_most_recent_keyframe(2.5)!
	for _ in 0 .. 3 { demuxer.next_frame()! }
	assert demuxer.cursor_presentation_timestamp_? == 2
	assert demuxer.earliest_evictable_frame_timestamp(2.5) == none
	assert demuxer.next_frame()!.timestamp == 3
	assert demuxer.latest_evictable_frame_timestamp(2.5) == none
}
