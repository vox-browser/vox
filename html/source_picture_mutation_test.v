module html

import dom

fn source_picture_test_document() &dom.Document {
	mut document := dom.Document.create(dom.URL{ value: 'https://example.test/' })
	mut navigable := &dom.Navigable{
		active_document_: document
		is_top_level_traversable_: true
	}
	navigable.traversable_navigable_ = navigable
	document.set_cached_navigable(navigable)
	return document
}

fn source_picture_test_element(document &dom.Document, name string) &dom.Element {
	return document.create_element_ns('http://www.w3.org/1999/xhtml', name) or { panic(err) }
}

fn test_source_insertion_updates_each_picture_image() {
	document := source_picture_test_document()
	mut picture := source_picture_test_element(document, 'picture')
	source_element := source_picture_test_element(document, 'source')
	first_image_element := source_picture_test_element(document, 'img')
	second_image_element := source_picture_test_element(document, 'img')
	mut picture_node := picture.as_node()
	picture_node.append_child(first_image_element.as_node())!
	picture_node.append_child(second_image_element.as_node())!

	first_image := html_image_element_model_for_dom_element(unsafe {
		&dom.HTMLImageElement(first_image_element)
	})
	second_image := html_image_element_model_for_dom_element(unsafe {
		&dom.HTMLImageElement(second_image_element)
	})
	assert first_image.update_count_ == 0
	assert second_image.update_count_ == 0

	picture_node.insert_before(source_element.as_node(), first_image_element.as_node(), false)
	assert first_image.update_count_ == 1
	assert second_image.update_count_ == 1
}

fn test_source_attribute_change_updates_only_following_picture_images() {
	document := source_picture_test_document()
	mut picture := source_picture_test_element(document, 'picture')
	preceding_image_element := source_picture_test_element(document, 'img')
	mut source_element := source_picture_test_element(document, 'source')
	following_image_element := source_picture_test_element(document, 'img')
	mut picture_node := picture.as_node()
	picture_node.append_child(preceding_image_element.as_node())!
	picture_node.append_child(source_element.as_node())!
	picture_node.append_child(following_image_element.as_node())!

	preceding_image := html_image_element_model_for_dom_element(unsafe {
		&dom.HTMLImageElement(preceding_image_element)
	})
	following_image := html_image_element_model_for_dom_element(unsafe {
		&dom.HTMLImageElement(following_image_element)
	})
	before_preceding := preceding_image.update_count_
	before_following := following_image.update_count_
	source_element.set_attribute_value('srcset', '/candidate.png 1x')
	assert preceding_image.update_count_ == before_preceding
	assert following_image.update_count_ == before_following + 1

	source_element.set_attribute_value('id', 'unrelated')
	assert preceding_image.update_count_ == before_preceding
	assert following_image.update_count_ == before_following + 1
}

fn test_source_move_and_removal_update_old_and_new_picture_images() {
	document := source_picture_test_document()
	mut old_picture := source_picture_test_element(document, 'picture')
	mut new_picture := source_picture_test_element(document, 'picture')
	source_element := source_picture_test_element(document, 'source')
	old_image_element := source_picture_test_element(document, 'img')
	new_image_element := source_picture_test_element(document, 'img')
	mut old_picture_node := old_picture.as_node()
	mut parent := source_picture_test_element(document, 'div').as_node()
	parent.append_child(old_picture_node)!
	parent.append_child(new_picture.as_node())!
	old_picture_node.append_child(source_element.as_node())!
	old_picture_node.append_child(old_image_element.as_node())!
	mut new_picture_node := new_picture.as_node()
	new_picture_node.append_child(new_image_element.as_node())!

	old_image := html_image_element_model_for_dom_element(unsafe {
		&dom.HTMLImageElement(old_image_element)
	})
	new_image := html_image_element_model_for_dom_element(unsafe {
		&dom.HTMLImageElement(new_image_element)
	})
	mut source_node := source_element.as_node()
	source_node.move_node(mut new_picture_node, none)!
	assert old_image.update_count_ == 1
	assert new_image.update_count_ == 1

	source_node.remove(false)
	assert old_image.update_count_ == 1
	assert new_image.update_count_ == 2
}
