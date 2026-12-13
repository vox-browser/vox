// Copyright (c) 2026, Ladybird contributors
// SPDX-License-Identifier: BSD-2-Clause
module browserjs

import html

fn test_webgl2_object_queries_are_exposed_and_preserve_object_lifetimes() {
	$if !darwin && !linux { return }
	mut document := html.parse_document('<canvas></canvas>')
	mut host := CanvasWebGLHost.create(document)
	mut runtime := Runtime.create()
	defer { runtime.close() }
	host.install(mut runtime)!
	runtime.evaluate_host('const __canvases=Object.create(null);function __canvasFor(s){return __canvases[s.bridgeKey]||(__canvases[s.bridgeKey]={state:s});}function __canvasDimension(s,key){return s[key];}function __element(s){return {state:s};}')!
	runtime.evaluate_host(webgl_bootstrap())!
	result := runtime.evaluate_host(r'(function(){
const gl=__webglContext({bridgeKey:"__created_webgl2_queries",width:2,height:2},"webgl2");
const gl1=__webglContext({bridgeKey:"__created_webgl1_queries",width:2,height:2},"webgl");
for(const name of ["isQuery","isSampler","isTransformFeedback"]){
 if(typeof gl[name]!=="function"||gl[name].length!==1||name in gl1)return "exposure";
 if(gl[name](null)!==false)return "null";
 try{gl[name]({});return "brand";}catch(error){if(!(error instanceof TypeError))return "error";}
}
const other=__webglContext({bridgeKey:"__created_webgl2_queries_other",width:2,height:2},"webgl2");
if(gl.isQuery(other.createQuery())||gl.isSampler(other.createSampler())||gl.isTransformFeedback(other.createTransformFeedback())||gl.getError()!==gl.NO_ERROR)return "foreign objects";
const query=gl.createQuery(),sampler=gl.createSampler(),feedback=gl.createTransformFeedback();
if(gl.isQuery(query)||!gl.isSampler(sampler)||gl.isTransformFeedback(feedback))return "generated names";
gl.beginQuery(gl.ANY_SAMPLES_PASSED,query);
if(!gl.isQuery(query))return "active query";
gl.endQuery(gl.ANY_SAMPLES_PASSED);
gl.bindTransformFeedback(gl.TRANSFORM_FEEDBACK,feedback);
if(!gl.isTransformFeedback(feedback))return "bound feedback";
gl.deleteQuery(query);gl.deleteSampler(sampler);gl.deleteTransformFeedback(feedback);
if(gl.isQuery(query)||gl.isSampler(sampler)||gl.isTransformFeedback(feedback))return "deleted";
return gl.getError()===gl.NO_ERROR;
})()')!
	assert result == 'true'
}
