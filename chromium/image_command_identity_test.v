module main

import dom
import html
import layout

fn test_replaced_image_commands_retain_the_html_element_identity() {
	address := dom.URL{value: 'https://image.test/'}
	mut document := html.parse_navigation_document('<!doctype html><style>body{margin:0}img{width:30px;height:20px;object-fit:cover}</style><img id="image" src="https://image.test/pixel.png">', address, address.origin(), none)!
	defer { document.finalize() }
	image := document.get_element_by_id('image') or { panic('missing image') }
	mut model := html.html_image_element_model_for_dom_element(unsafe { &dom.HTMLImageElement(image) })
	model.set_fetch_hook(fn (_ dom.URL) !html.DecodedImageData {
		return html.BitmapDecodedImageData.create([html.BitmapDecodedImageFrame{
			frame: dom.DecodedImageFrame_.create(&dom.Bitmap_{
				width: 2
				height: 2
				pitch: 8
				data: [u8(255)].repeat(16)
			})
		}], 0, false)
	})
	model.update_the_image_data(false, false)
	_ = layout.layout_document_typed_in_viewport(document, 200, 100)
	commands := layout.display_list_commands(document.record_display_list() or { panic('missing commands') })
	images := commands.filter(it.kind == 'draw_replaced_image')
	assert images.len == 1
	assert images[0].image().image_element_id == image.as_node().unique_id().value()
}
