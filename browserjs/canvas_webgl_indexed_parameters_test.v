// Copyright (c) 2026, Ladybird contributors
// SPDX-License-Identifier: BSD-2-Clause
module browserjs

import html

fn test_public_indexed_queries_preserve_wrapper_identity_and_feedback_scope() {
	$if !darwin && !linux { return }
	mut document := html.parse_document('<canvas></canvas>')
	mut host := CanvasWebGLHost.create(document)
	mut runtime := Runtime.create()
	defer { runtime.close() }
	host.install(mut runtime)!
	runtime.evaluate_host('const __canvases=Object.create(null);function __canvasFor(s){return __canvases[s.bridgeKey]||(__canvases[s.bridgeKey]={state:s});}function __canvasDimension(s,key){return s[key];}function __element(s){return {state:s};}')!
	runtime.evaluate_host(webgl_bootstrap())!
	result := runtime.evaluate_host(r'(function(){
const gl=__webglContext({bridgeKey:"__created_indexed_parameters",width:2,height:2},"webgl2");
if(typeof gl.getIndexedParameter!=="function"||gl.getIndexedParameter.length!==2)return "exposure";
const buffer=gl.createBuffer(),alignment=gl.getParameter(gl.UNIFORM_BUFFER_OFFSET_ALIGNMENT);
gl.bindBuffer(gl.UNIFORM_BUFFER,buffer);gl.bufferData(gl.UNIFORM_BUFFER,alignment*4+64,gl.DYNAMIC_DRAW);
gl.bindBuffer(gl.UNIFORM_BUFFER,null);gl.bindBufferRange(gl.UNIFORM_BUFFER,1,buffer,alignment,64);
if(gl.getParameter(gl.UNIFORM_BUFFER_BINDING)!==buffer)return "generic binding";
if(gl.getIndexedParameter(gl.UNIFORM_BUFFER_BINDING,1)!==buffer||gl.getIndexedParameter(gl.UNIFORM_BUFFER_START,1)!==alignment||gl.getIndexedParameter(gl.UNIFORM_BUFFER_SIZE,1)!==64)return "range";
if(gl.getIndexedParameter(gl.UNIFORM_BUFFER_BINDING,0)!==null)return "empty";
gl.bindBufferBase(gl.TRANSFORM_FEEDBACK_BUFFER,0,buffer);
const feedback=gl.createTransformFeedback();gl.bindTransformFeedback(gl.TRANSFORM_FEEDBACK,feedback);
if(gl.getParameter(gl.TRANSFORM_FEEDBACK_BINDING)!==feedback||gl.getIndexedParameter(gl.TRANSFORM_FEEDBACK_BUFFER_BINDING,0)!==null)return "feedback isolation";
gl.bindTransformFeedback(gl.TRANSFORM_FEEDBACK,null);
if(gl.getIndexedParameter(gl.TRANSFORM_FEEDBACK_BUFFER_BINDING,0)!==buffer)return "default feedback";
const count=gl.getParameter(gl.MAX_UNIFORM_BUFFER_BINDINGS);
if(gl.getIndexedParameter(gl.UNIFORM_BUFFER_BINDING,count)!==null||gl.getError()!==gl.INVALID_VALUE)return "index";
if(gl.getIndexedParameter(0xbad,0)!==null||gl.getError()!==gl.INVALID_ENUM)return "target";
return gl.getError()===gl.NO_ERROR;
})()')!
	assert result == 'true'
}
