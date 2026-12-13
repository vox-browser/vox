module mediasourceextensions

fn test_reader_must_seek_to_the_group_protected_from_eviction() {
	mut demuxer := TrackBufferDemuxer.create(WebMTrackInfo{number: 1, type_: .video})
	demuxer.add_coded_frame(DemuxedCodedFrame{track_number: 1, timestamp: 0, decode_timestamp: 0, duration: 1, is_keyframe: true})
	demuxer.add_coded_frame(DemuxedCodedFrame{track_number: 1, timestamp: 20, decode_timestamp: 20, duration: 1, is_keyframe: true})
	if _ := demuxer.next_frame() { assert false } else { assert err.msg() == 'InvalidState: Seek before reading' }
	demuxer.seek_to_most_recent_keyframe(20)!
	assert demuxer.next_frame()!.timestamp == 20
}
