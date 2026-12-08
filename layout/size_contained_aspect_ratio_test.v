module layout

import html

fn test_size_contained_ratio_box_uses_normal_automatic_width() {
 for intrinsic in ['none', '1px 3px'] {
  mut document := html.parse_document('<!doctype html><style>body{margin:0}
   #parent{width:200px}#box{contain:size;contain-intrinsic-size:${intrinsic};aspect-ratio:2}
   </style><div id="parent"><div id="box"></div></div>')
  result := run_document_layout(document, 400, 300) or { panic('layout') }
  box := used_for_id(result, 'box')
  assert box.content_width().to_double() == 200
  assert box.content_height().to_double() == 100
  document.finalize()
 }
}

fn test_absolute_ratio_height_is_definite_for_descendant_percentages() {
 for height in ['auto', 'calc-size(auto, size + 20px)'] {
  mut document := html.parse_document('<!doctype html><style>body{margin:0}
   #parent{position:relative;width:200px;height:200px}
   #box{position:absolute;left:0;right:0;contain:size;aspect-ratio:2;height:${height}}
   #child{height:50%}</style><div id="parent"><div id="box"><div id="child"></div></div></div>')
  result := run_document_layout(document, 400, 300) or { panic('layout') }
  box := used_for_id(result, 'box')
  child := used_for_id(result, 'child')
  expected := if height == 'auto' { 100.0 } else { 120.0 }
  assert box.content_height().to_double() == expected
  assert child.content_height().to_double() == expected / 2
  document.finalize()
 }
}
