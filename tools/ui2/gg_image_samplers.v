@[has_globals]
module gg

import sokol.gfx

#define VOX_GG_SHARED_IMAGE_SAMPLERS

struct VoxImageSamplerKey {
	min_filter    gfx.Filter
	mag_filter    gfx.Filter
	mipmap_filter gfx.Filter
	wrap_u        gfx.Wrap
	wrap_v        gfx.Wrap
}

struct VoxImageSampler {
	key     VoxImageSamplerKey
	sampler gfx.Sampler
}

// GG uses the same few sampler configurations across decoded and streaming
// images. Keep those handles for the lifetime of its Sokol device.
__global vox_image_samplers [8]VoxImageSampler

fn vox_make_image_sampler(desc &gfx.SamplerDesc) gfx.Sampler {
	key := VoxImageSamplerKey{desc.min_filter, desc.mag_filter, desc.mipmap_filter, desc.wrap_u, desc.wrap_v}
	for idx, entry in vox_image_samplers {
		if entry.sampler.id == 0 {
			sampler := gfx.make_sampler(desc)
			if gfx.query_sampler_state(sampler) == .valid {
				vox_image_samplers[idx] = VoxImageSampler{key, sampler}
				return sampler
			}
			gfx.destroy_sampler(sampler)
			return gfx.Sampler{}
		}
		if entry.key == key {
			return entry.sampler
		}
	}
	// Other configurations retain the normal per-image ownership.
	return gfx.make_sampler(desc)
}

fn vox_destroy_image_sampler(sampler gfx.Sampler) {
	for entry in vox_image_samplers {
		if entry.sampler.id == sampler.id { return }
	}
	gfx.destroy_sampler(sampler)
}

fn vox_reset_image_samplers() {
	// gfx.shutdown() has already destroyed the device's samplers.
	vox_image_samplers = [8]VoxImageSampler{}
}

fn (mut img Image) vox_finish_image_upload(desc &gfx.SamplerDesc) {
	if gfx.query_image_state(img.simg) == .valid {
		img.ssmp = vox_make_image_sampler(desc)
		img.simg_ok = gfx.query_sampler_state(img.ssmp) == .valid
	}
	if !img.simg_ok {
		gfx.destroy_image(img.simg)
		vox_destroy_image_sampler(img.ssmp)
		img.simg = gfx.Image{}
		img.ssmp = gfx.Sampler{}
	}
}
