// Included in Sokol's Metal backend before image creation and frame submission.
static bool vox_gg_metal_begin_frame_commands(void) {
    if (_sg.mtl.cmd_buffer) return true;
    dispatch_semaphore_wait(_sg.mtl.sem, DISPATCH_TIME_FOREVER);
    _sg.mtl.cmd_buffer = _sg.desc.mtl_use_command_buffer_with_retained_references
        ? [_sg.mtl.cmd_queue commandBuffer] : [_sg.mtl.cmd_queue commandBufferWithUnretainedReferences];
    if (!_sg.mtl.cmd_buffer) {
        dispatch_semaphore_signal(_sg.mtl.sem);
        return false;
    }
    [_sg.mtl.cmd_buffer enqueue];
    [_sg.mtl.cmd_buffer addCompletedHandler:^(id<MTLCommandBuffer> completed) {
        (void)completed;
        dispatch_semaphore_signal(_sg.mtl.sem);
    }];
    return true;
}

// An aborted paint can leave a compute-only frame. Submit it before destroying
// its backend or returning the frame slot after an encoder allocation fails.
static void vox_gg_metal_submit_compute_only_frame(void) {
    if (!_sg.mtl.cmd_buffer) return;
    [_sg.mtl.cmd_buffer commit];
    _sg.mtl.cmd_buffer = nil;
}

SOKOL_API_IMPL void* vox_gg_metal_begin_compute_prepass(const void* device, void** command_buffer) {
    if (!_sg.mtl.valid || !_sg.mtl.cmd_queue || _sg.mtl.cmd_encoder
        || (__bridge const void*)_sg.mtl.device != device) return NULL;
    bool started = nil == _sg.mtl.cmd_buffer;
    if (!vox_gg_metal_begin_frame_commands()) return NULL;
    id<MTLComputeCommandEncoder> encoder = [_sg.mtl.cmd_buffer computeCommandEncoder];
    if (!encoder) {
        if (started) vox_gg_metal_submit_compute_only_frame();
        return NULL;
    }
    *command_buffer = (__bridge void*)_sg.mtl.cmd_buffer;
    return (__bridge void*)encoder;
}

static NSUInteger vox_gg_metal_initial_uniform_capacity(NSUInteger limit) {
#if TARGET_OS_OSX && defined(__arm64__)
    const NSUInteger initial = 256u * 1024u;
    if (limit > initial && _sg.mtl.device.hasUnifiedMemory
        && !getenv("VOX_GG_EAGER_UNIFORMS")) return initial;
#endif
    return limit;
}

static bool vox_gg_metal_reserve_uniforms(size_t bytes) {
    const NSUInteger offset = (NSUInteger)_sg.mtl.cur_ub_offset;
    const NSUInteger limit = (NSUInteger)_sg.mtl.ub_size;
    if (offset > limit || bytes > limit - offset) {
        _sg.next_draw_valid = false;
        return false;
    }
    const NSUInteger required = offset + bytes;
    const unsigned slot = _sg.mtl.cur_frame_rotate_index;
    id<MTLBuffer> previous = _sg.mtl.uniform_buffers[slot];
    if (previous && required <= previous.length) return true;
    NSUInteger capacity = previous.length * 2;
    if (capacity > limit) capacity = limit;
    if (capacity < required) capacity = required;
    id<MTLBuffer> buffer = nil;
#ifdef VOX_TEST_GG_METAL_TRANSFER
    if (!vox_test_gg_metal_fail_allocation)
#endif
        buffer = [_sg.mtl.device newBufferWithLength:capacity
            options:MTLResourceCPUCacheModeWriteCombined | MTLResourceStorageModeShared];
    if (!buffer) {
        _SG_ERROR(METAL_CREATE_BUFFER_FAILED);
        _sg.next_draw_valid = false;
        return false;
    }
    if (previous) {
        // Offsets are frame-relative. Earlier draws and still active uniform
        // bindings reference the old buffer until they are explicitly updated.
        id<MTLBuffer> retained = previous;
        [_sg.mtl.cmd_buffer addCompletedHandler:^(id<MTLCommandBuffer> completed) {
            (void)completed;
            (void)retained;
        }];
        _SG_OBJC_RELEASE(previous);
    }
    _sg.mtl.uniform_buffers[slot] = buffer;
    _sg.mtl.cur_ub_base_ptr = (uint8_t*)buffer.contents;
    _sg.mtl.vox_uniform_buffer_grew = true;
    return true;
}

static id<MTLTexture> vox_gg_metal_make_texture(MTLTextureDescriptor *descriptor,
    _sg_image_t *image, const char *label) {
#if TARGET_OS_OSX && defined(__arm64__)
    // GG clears depth/stencil every pass and resolves color before throwing
    // away the individual MSAA samples. Metal can keep those attachments in
    // tile memory without allocating backing pages.
    if (label && strcmp(label, "vox-gg-discard-attachment") == 0
        && _sg.mtl.device.hasUnifiedMemory && !getenv("VOX_GG_BACKED_ATTACHMENTS")) {
        const MTLTextureUsage usage = descriptor.usage;
        descriptor.usage = MTLTextureUsageRenderTarget;
        descriptor.storageMode = MTLStorageModeMemoryless;
        id<MTLTexture> texture = [_sg.mtl.device newTextureWithDescriptor:descriptor];
        descriptor.storageMode = MTLStorageModePrivate;
        descriptor.usage = usage;
        if (texture) return texture;
    }
    if (_sg.mtl.device.hasUnifiedMemory && descriptor.storageMode == MTLStorageModePrivate
        && descriptor.textureType == MTLTextureType2D
        && descriptor.usage == (MTLTextureUsageRenderTarget | MTLTextureUsageShaderRead)
        && (descriptor.pixelFormat == MTLPixelFormatBGRA8Unorm
            || descriptor.pixelFormat == MTLPixelFormatRGBA8Unorm)
        && !getenv("VOX_GG_PRIVATE_TRANSFERS")) {
        descriptor.storageMode = MTLStorageModeShared;
        id<MTLTexture> texture = [_sg.mtl.device newTextureWithDescriptor:descriptor];
        descriptor.storageMode = MTLStorageModePrivate;
        if (texture) {
            image->mtl.vox_host_transfer = true;
            _sg.mtl.vox_host_transfers = true;
            return texture;
        }
    }
#endif
    return [_sg.mtl.device newTextureWithDescriptor:descriptor];
}

static bool vox_gg_metal_finish_frame(unsigned slot) {
    id<MTLCommandBuffer> commands = _sg.mtl.vox_submitted[slot];
    if (!commands) return true;
    [commands waitUntilCompleted];
    const bool ok = commands.status == MTLCommandBufferStatusCompleted;
    _SG_OBJC_RELEASE(_sg.mtl.vox_submitted[slot]);
    return ok;
}

static bool vox_gg_metal_finish_frames(void) {
    bool ok = true;
    for (unsigned i = 0; i < SG_NUM_INFLIGHT_FRAMES; ++i)
        if (!vox_gg_metal_finish_frame(i)) ok = false;
    return ok;
}

// Keep submitted frames reachable until the next CPU transfer. The current
// unsubmitted frame is flushed by the transfer. Frame rotation still belongs
// to Sokol, including its completion handlers and uniform-buffer semaphore.
static void vox_gg_metal_track_frame(void) {
    if (!_sg.mtl.vox_host_transfers) return;
    unsigned slot = _sg.mtl.cur_frame_rotate_index;
    if (!vox_gg_metal_finish_frame(slot)) _sg.mtl.vox_frame_failed = true;
    _sg.mtl.vox_submitted[slot] = _sg.mtl.cmd_buffer;
    _SG_OBJC_RETAIN(_sg.mtl.vox_submitted[slot]);
}
