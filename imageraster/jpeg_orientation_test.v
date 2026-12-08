module imageraster

import encoding.base64
import stbi
import yuv

// Upstream fdba8ea86005, Tests/LibGfx/test-inputs/jpg/exif-orientation-1.jpg.
const oriented_jpeg_fixture = '/9j/4QAiRXhpZgAASUkqAAgAAAABABIBAwABAAAAAQAAAAAAAAD/4AAQSkZJRgABAQAAAQABAAD/2wBDAAEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQH/2wBDAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQH/wAARCAAUACgDAREAAhEBAxEB/8QAFwABAQEBAAAAAAAAAAAAAAAAAAoJC//EADEQAAABBQwLAQAAAAAAAAAAAAAGFBYXGAQFBwgKExUkVlelpgMJNDZHSIaIxtXWyP/EABkBAQEBAQEBAAAAAAAAAAAAAAAKCAcLCf/EADURAAABBgcPBQAAAAAAAAAAAAAGBwgUFRcJFhgZWKfXBAUKJTdGSVZXhoilxcjVAyMmNTb/2gAMAwEAAhEDEQA/AMXx8pxfwAANKNXnxe6A81GW0lcy94+giFfDUNGrxj9qw0oGWxCuAAIlV8wr2qwMm/Tj1RJkuDFozVzJBWri9id7hEqQtUxjrMwXzCvarAyb9OEyXBi0Zq5kgrVwne4RKkLVMY6zMVMyaQmnkjHtqLncSZIazkjdZdZO0akS+KY3U07xnh5Qb1bedG5rVZifdM9GzhbSLpi0Bpv+SYQzqHryrI//ACYsC6b8RZN0VcpRQFiymVHEpPpWcvNHGK4p3Aq8TPFfq+cKDF2XPdL8XHNd13s3ObSK7y2XHbI/6Rv202nfkj+iazNZOKFBfvmu1MseRc7u83F19OI2X4nR1o5ITviRxOa3QS2GVmnitBBjyLnd3m4uvpwfidHWjkhO+JCa3QS2GVmnitBHJvHvQDl4AAsUkmvP32r/AKOEAeHOaLrjZ7RxqhGfPbdvrwsUEAY1QAAP/9k='

fn test_jpeg_decoding_and_orientation_preserve_quadrant_colors() {
	bytes := base64.decode(oriented_jpeg_fixture)
	assert yuv.jpeg_exif_orientation(bytes)? == 1
	decoded := stbi.load_from_memory(bytes.data, bytes.len)!
	defer { decoded.free() }
	assert decoded.width == 40 && decoded.height == 20
	pixels := unsafe { decoded.data.vbytes(decoded.width * decoded.height * 4) }
	corners := ['rlby', 'lryb', 'yblr', 'byrl', 'rbly', 'bryl', 'ylbr', 'lyrb']
	for orientation in 1 .. 9 {
		image := orient_rgba(pixels, decoded.width, decoded.height, decoded.width * 4, orientation)?
		positions := [[2, 2], [image.width - 3, 2], [2, image.height - 3], [image.width - 3, image.height - 3]]
		for i, position in positions {
			offset := (position[1] * image.width + position[0]) * 4
			r, g, b := image.pixels[offset], image.pixels[offset + 1], image.pixels[offset + 2]
			color := if r > 200 && g > 200 && b < 80 { u8(`y`) } else if r > 200 { u8(`r`) }
				else if g > 200 { u8(`l`) } else if b > 200 { u8(`b`) } else { u8(`?`) }
			assert color == corners[orientation - 1][i]
		}
	}
}
