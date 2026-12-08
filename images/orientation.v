module main

import dom
import imageraster

fn browser_orient_image_bitmap(bitmap &dom.Bitmap_, orientation int) ?&dom.Bitmap_ {
	if orientation == 1 { return bitmap }
	image := imageraster.orient_rgba(bitmap.data, bitmap.width, bitmap.height, bitmap.pitch, orientation)?
	return &dom.Bitmap_{
		width: image.width
		height: image.height
		pitch: image.width * 4
		data: image.pixels
		format: bitmap.format
		alpha_type: bitmap.alpha_type
		native_rows_are_top_down: bitmap.native_rows_are_top_down
	}
}
