#pragma once

#ifndef VOX_GG_SHARED_IMAGE_SAMPLERS
// Plain V builds use stock GG, which allocates a sampler for each decoded
// or streaming image. GG sets the image capacity in sapp.create_desc() but
// doesn't expose the descriptor before gfx.setup() creates the device.
static inline void vox_sokol_setup(const sg_desc *source) {
    sg_desc desc = *source;
    if (desc.sampler_pool_size == 0 && desc.image_pool_size > 0) {
        // Retain Sokol's default 64 slots for fonts and other renderer state.
        desc.sampler_pool_size = desc.image_pool_size + 64;
    }
    sg_setup(&desc);
}

// Included after sokol_gfx.h, before the generated sokol.gfx.setup call.
#define sg_setup(desc) vox_sokol_setup(desc)
#endif
