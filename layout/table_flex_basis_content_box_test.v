module layout

import html

fn test_table_flex_basis_includes_content_box_padding_and_border() {
 for sizing in ['content-box', 'border-box'] {
  mut document := html.parse_document('<!doctype html><style>body{margin:0}
   #parent{display:flex;width:300px}
   #item{display:table;flex:0 0 80px;height:30px;border:10px solid;padding:5px;box-sizing:${sizing}}
   </style><div id="parent"><div id="item"></div></div>')
  run_document_layout(document, 400, 300) or { panic('layout') }
  rect := (document.get_element_by_id('item') or { panic('item') }).get_bounding_client_rect()
  assert rect.width == if sizing == 'content-box' { 110.0 } else { 80.0 }, '${sizing}: ${rect.width}'
  document.finalize()
 }
}

fn test_table_auto_flex_basis_preserves_width_border_box_semantics() {
 mut document := html.parse_document('<!doctype html><style>body{margin:0}
  #parent{display:flex;width:300px}
  #item{display:table;flex:none;width:80px;height:30px;border:10px solid}
  </style><div id="parent"><div id="item"></div></div>')
 run_document_layout(document, 400, 300) or { panic('layout') }
 rect := (document.get_element_by_id('item') or { panic('item') }).get_bounding_client_rect()
 assert rect.width == 80
 document.finalize()
}
