// Included in Sokol's Metal backend before image creation and frame submission.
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
