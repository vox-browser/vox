module webgl

fn test_webgl1_rejects_sized_internal_formats_before_reading_pixels() {
	mut context := WebGLRenderingContext.new(.webgl1, WebGLContextAttributes{}, [])
	texture := context.create_texture()
	context.bind_texture(texture_2d, texture)
	context.tex_image2d(texture_2d, 0, rgba, 1, 1, 0, rgba, unsigned_byte, [u8(255), 0, 0, 255])
	assert context.get_error() == no_error
	image := WebGLTextureImageSource{
		kind:  .image_data
		frame: WebGLBitmap{
			width:  1
			height: 1
			pixels: [u8(0), 255, 0, 255]
		}
	}
	empty := WebGLTextureImageSource{ kind: .offscreen_canvas }
	for internal_format in [0x8058, 0x8814] {
		type_ := if internal_format == 0x8058 { unsigned_byte } else { gl_float }
		context.tex_image2d_null(texture_2d, 0, internal_format, 1, 1, 0, rgba, type_)
		assert context.get_error() == invalid_value
		context.tex_image2d(texture_2d, 0, GLenum(internal_format), 1, 1, 0, rgba, type_, [])
		assert context.get_error() == invalid_value
		for source in [image, empty] {
			context.tex_image2d_source(texture_2d, 0, internal_format, rgba, type_, source, none, 0)!
			assert context.get_error() == invalid_value
		}
	}
	fbo := context.create_framebuffer()
	context.bind_framebuffer(framebuffer, fbo)
	context.framebuffer_texture2d(framebuffer, color_attachment0, texture_2d, texture, 0)
	assert context.read_pixels(0, 0, 1, 1, rgba, unsigned_byte) == [u8(255), 0, 0, 255]
	assert context.get_error() == no_error
}

fn test_webgl2_accepts_sized_internal_format() {
	mut context := WebGLRenderingContext.new(.webgl2, WebGLContextAttributes{}, [])
	texture := context.create_texture()
	context.bind_texture(texture_2d, texture)
	context.tex_image2d_null(texture_2d, 0, 0x8058, 1, 1, 0, rgba, unsigned_byte)
	assert context.get_error() == no_error
}
