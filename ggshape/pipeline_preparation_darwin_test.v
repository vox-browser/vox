// vtest build: macos
module ggshape

import platform

fn test_document_pipeline_preparation_joins_at_first_gg_use() {
	if prepare_document_pipelines_early {
		assert document_pipelines_need_preparation()
		assert submit_document_pipelines()
		assert gpu.pipelines_pending
		assert !document_pipelines_need_preparation()
		assert !submit_document_pipelines()
	}
	mut shape := C.VoxGraphiteShape{}
	shape.matrix = [f32(1), 0, 0, 0, 1, 0, 0, 0, 1]!
	shape.rect = [f32(2), 2, 14, 12, 4, 4, 4, 4, 4, 4, 4, 4]!
	shape.fill = 1
	shape.anti_alias = 1
	shape.alpha = 255
	shape.red = 255
	mut first := []u8{len: 16 * 16 * 4}
	if !prepare_document_pipelines_early {
		// The queue can start ahead of the first draw, which prepares pipelines.
		assert start_shared_queue()
		assert gpu.ctx != unsafe { nil }
		assert gpu.pipelines_deferred == eager_document_pipelines
		assert !start_shared_queue()
	}
	// A context prepared ahead of the first draw is the one that draw uses.
	started := gpu.ctx
	unprepared := gpu.ctx == unsafe { nil } || gpu.pipelines_deferred
	assert prepare_shared_context() == unprepared
	prepared := gpu.ctx
	assert prepared != unsafe { nil } && !gpu.pipelines_deferred
	assert started == unsafe { nil } || voidptr(started) == voidptr(prepared)
	assert !prepare_shared_context()
	mut scratch := platform.begin_thread_scratch('first document pipeline')
	ctx := context() or { panic(err) }
	assert voidptr(ctx) == voidptr(prepared)
	first_drawn := draw(first.data, 16, 16, 16 * 4, 0, &shape)
	scratch.finish()
	assert first_drawn == 1
	assert first[(6 * 16 + 8) * 4 + 2] == 255
	assert !gpu.pipelines_pending
	finish_document_pipelines()
	current := context() or { panic(err) }
	assert voidptr(current) == voidptr(ctx)

	// Exercise a new pipeline, then return to the original one after the
	// allocations from the first draw's scratch scope have been released.
	shape.force_msaa = 1
	mut later := []u8{len: first.len}
	assert draw(later.data, 16, 16, 16 * 4, 0, &shape) == 1
	assert later[(6 * 16 + 8) * 4 + 2] == 255
	shape.force_msaa = 0
	shape.red = 0
	shape.blue = 255
	mut repeated := []u8{len: first.len}
	assert draw(repeated.data, 16, 16, 16 * 4, 0, &shape) == 1
	for offset := 0; offset < first.len; offset += 4 {
		assert repeated[offset] == first[offset + 2]
		assert repeated[offset + 1] == first[offset + 1]
		assert repeated[offset + 2] == first[offset]
		assert repeated[offset + 3] == first[offset + 3]
	}
}
