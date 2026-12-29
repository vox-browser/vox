// Metal pixel transfers and filtering; geometry, kernels and filter bounds are
// owned by V.
#include "../platform/native_state.h"
#import <Foundation/Foundation.h>
#import <Metal/Metal.h>
#include <stdint.h>
#include <stdlib.h>
// Cocoa imports type-generic macros before V's C math declarations.
#undef remainder
#undef fma
#if __has_feature(objc_arc)
#define VOX_SHADOW_RELEASE(value) ((void)0)
#else
#define VOX_SHADOW_RELEASE(value) [(value) release]
#endif
VOX_NATIVE_STATE id<MTLDevice> vox_shadow_device;
VOX_NATIVE_STATE id<MTLCommandQueue> vox_shadow_queue;
VOX_NATIVE_STATE id<MTLComputePipelineState> vox_shadow_pipeline;
VOX_NATIVE_STATE id<MTLRenderPipelineState> vox_shadow_render_pipeline;
VOX_NATIVE_STATE bool vox_shadow_render_attempted;
VOX_NATIVE_STATE id<MTLRenderPipelineState> vox_blur_composite_pipeline;
VOX_NATIVE_STATE id<MTLRenderPipelineState> vox_blur_resize_pipeline;

typedef enum { VoxCompute, VoxMask, VoxComposite, VoxResize } VoxFilterPipeline;

// This pass carries source bounds instead of an affine mapping.
#define VOX_BLUR_RESIZE 3

static bool vox_shadow_make_pipeline(VoxFilterPipeline pipeline) {
  bool render = pipeline != VoxCompute;
  bool composite = pipeline == VoxComposite;
  bool resize = pipeline == VoxResize;
  @autoreleasepool {
    NSString *common =
        @"#include <metal_stdlib>\nusing namespace metal;\n"
        @"struct BlurInfo {int count,axis; int2 lo,hi;};"
        @"float4 filter_value(texture2d<float,access::sample> src, float2 coord, "
        @"constant float2* weights, constant BlurInfo& info) {"
        @"constexpr sampler s(coord::pixel,address::clamp_to_zero,filter::linear); "
        @"float4 sum=float4(0); "
        @"if(info.count==0) sum=src.sample(s,coord); else if(info.axis==2) { "
        @"int side=int(sqrt(float(info.count))); int radius=side/2; "
        @"for(int i=0;i<info.count;i++) {float2 offset=float2(i%side-radius,i/side-radius); "
        @"sum+=weights[i/2][i%2]*src.sample(s,coord+offset);}} else {for(int "
        @"i=0;i<info.count;i++) {float2 tap=float2(weights[i]); float2 "
        @"dir=info.axis==0?float2(1,0):float2(0,1); "
        @"float2 q=coord+tap.x*dir;"
        // Chromium 157's Skia linear inset keeps bilinear reads inside
        // the crop. Even a horizontal tap can touch its top or bottom.
        // Limit the inset to half the span for one-texel dimensions.
        @"if(info.hi.y>0){float2 lo=float2(info.lo),hi=float2(info.hi);"
        @"float2 inset=min(float2(0.50001f),(hi-lo)*0.5f);"
        @"float2 edge=clamp(q,lo+inset,hi-inset);"
        @"float2 coverage=saturate(1.0f-abs(q-edge));"
        @"tap.y*=coverage.x*coverage.y;q=edge;}"
        @"sum+=tap.y*src.sample(s,q);}} "
        @"return sum;}"
        @"float4 filter_colors(float4 c, constant float* matrices, int count){"
        // CSS color matrices act on straight colors. Clamp after each
        // operation, then premultiply once for the next pass.
        @"if(count==0 || c.a==0) return c;"
        @"c.rgb/=c.a;"
        @"for(int i=0;i<count;i++) {float4 v;"
        @"for(int row=0;row<4;row++){constant float* a=matrices+20*i+5*row;"
        @"v[row]=dot(float4(a[0],a[1],a[2],a[3]),c)+a[4];}"
        @"c=saturate(v);}"
        @"return float4(c.rgb*c.a,c.a);}";
    NSString *entry = render
        ? @"vertex float4 filter_triangle(uint i [[vertex_id]]) {"
          @"float2 p[3]={float2(-1,-1),float2(3,-1),float2(-1,3)};return float4(p[i],0,1);}"
          @"fragment float4 filter_fragment(float4 p [[position]],"
          @"texture2d<float,access::sample> src [[texture(0)]],"
          @"constant float4& m [[buffer(0)]],constant float2* weights [[buffer(1)]],"
          @"constant BlurInfo& info [[buffer(2)]],constant int& count [[buffer(3)]],"
          @"constant float* matrices [[buffer(4)]]) {"
          @"float4 c=filter_value(src,p.xy*m.xy+m.zw,weights,info);"
          @"c=filter_colors(c,matrices,count);"
          // A final resample can carry the clipped quad's first pixel
          // and its coverage instead of kernel subset bounds.
          @"if(info.count==0 && any(info.hi!=0)){"
          @"float2 edge=as_type<float2>(info.hi);"
          @"float2 a=select(float2(1),edge,(int2(p.xy)==info.lo)&(info.hi!=0));"
          @"c*=min(a.x,a.y);}return c;}"
        : @"kernel void filter(texture2d<float,access::sample> src [[texture(0)]],"
          @"texture2d<float,access::write> dst [[texture(1)]],"
          @"constant float4& m [[buffer(0)]],constant float2* weights [[buffer(1)]],"
          @"constant BlurInfo& info [[buffer(2)]],constant int& count [[buffer(3)]],"
          @"constant float* matrices [[buffer(4)]],uint2 p [[thread_position_in_grid]]) {"
          @"if(p.x>=dst.get_width()||p.y>=dst.get_height()) return;"
          @"dst.write(filter_colors(filter_value(src,(float2(p)+.5)*m.xy+m.zw,weights,info),matrices,count),p);}";
    if (resize) {
      // Map the rectangle's four corners independently. The rasterizer
      // interpolates the sampling coordinates on each of the two triangles.
      entry =
          @"struct Corner {float4 p [[position]];float2 uv;};"
          @"vertex Corner filter_triangle(uint i [[vertex_id]],constant float4& bounds [[buffer(0)]],"
          @"constant float2& extent [[buffer(1)]]) {"
          @"Corner v;v.p=float4(i<2?-extent.x:extent.x,i%2?-extent.y:extent.y,0,1);"
          @"v.uv=float2(i<2?bounds.x:bounds.z,i%2?bounds.w:bounds.y);return v;}"
          @"fragment float4 filter_fragment(Corner v [[stage_in]],"
          @"texture2d<float,access::sample> src [[texture(0)]],constant BlurInfo& info [[buffer(2)]],"
          @"constant int& count [[buffer(3)]],"
          @"constant float* matrices [[buffer(4)]]) {"
          @"constexpr sampler s(coord::pixel,address::clamp_to_zero,filter::linear);"
          @"return filter_colors(src.sample(s,v.uv-float2(info.lo)),matrices,count);}";
    }
    NSError *error = nil;
    id<MTLLibrary> library = [vox_shadow_device newLibraryWithSource:[common stringByAppendingString:entry]
                                                           options:nil error:&error];
    if (library && render) {
      id<MTLFunction> vertex = [library newFunctionWithName:@"filter_triangle"];
      id<MTLFunction> fragment = [library newFunctionWithName:@"filter_fragment"];
      MTLRenderPipelineDescriptor *desc = [MTLRenderPipelineDescriptor new];
      desc.vertexFunction = vertex;
      desc.fragmentFunction = fragment;
      desc.colorAttachments[0].pixelFormat = MTLPixelFormatR8Unorm;
      if (resize) {
        desc.colorAttachments[0].pixelFormat = MTLPixelFormatRGBA8Unorm;
        vox_blur_resize_pipeline = [vox_shadow_device newRenderPipelineStateWithDescriptor:desc error:&error];
      } else if (composite) {
        MTLRenderPipelineColorAttachmentDescriptor *color = desc.colorAttachments[0];
        color.pixelFormat = MTLPixelFormatRGBA8Unorm;
        color.blendingEnabled = YES;
        color.sourceRGBBlendFactor = color.sourceAlphaBlendFactor = MTLBlendFactorOne;
        color.destinationRGBBlendFactor = color.destinationAlphaBlendFactor = MTLBlendFactorOneMinusSourceAlpha;
        vox_blur_composite_pipeline = [vox_shadow_device newRenderPipelineStateWithDescriptor:desc error:&error];
      } else {
        vox_shadow_render_pipeline = [vox_shadow_device newRenderPipelineStateWithDescriptor:desc error:&error];
      }
      VOX_SHADOW_RELEASE(desc);
      VOX_SHADOW_RELEASE(fragment);
      VOX_SHADOW_RELEASE(vertex);
    } else if (library) {
      id<MTLFunction> function = [library newFunctionWithName:@"filter"];
      vox_shadow_pipeline = [vox_shadow_device newComputePipelineStateWithFunction:function error:&error];
      VOX_SHADOW_RELEASE(function);
    }
    VOX_SHADOW_RELEASE(library);
    if (error) fprintf(stderr, "%s\n", error.description.UTF8String);
    if (resize) return vox_blur_resize_pipeline != nil;
    if (composite) return vox_blur_composite_pipeline != nil;
    return render ? vox_shadow_render_pipeline != nil : vox_shadow_pipeline != nil;
  }
}

static bool vox_shadow_encode_render(id<MTLCommandBuffer> command, id<MTLTexture> input,
                                    id<MTLTexture> output, float *mapping, float *pairs, int info[6],
                                    bool composite, const float *matrices, int count) {
  bool resize = info[1] == VOX_BLUR_RESIZE;
  MTLRenderPassDescriptor *pass = [MTLRenderPassDescriptor renderPassDescriptor];
  pass.colorAttachments[0].texture = output;
  if (resize) pass.colorAttachments[0].clearColor = MTLClearColorMake(0, 0, 0, 0);
  pass.colorAttachments[0].loadAction = resize ? MTLLoadActionClear : composite ? MTLLoadActionLoad : MTLLoadActionDontCare;
  pass.colorAttachments[0].storeAction = MTLStoreActionStore;
  id<MTLRenderCommandEncoder> enc = [command renderCommandEncoderWithDescriptor:pass];
  if (!enc) return false;
  if (resize) {
    float extent[] = {1.f - 2.f / output.width, 1.f - 2.f / output.height};
    [enc setRenderPipelineState:vox_blur_resize_pipeline];
    [enc setVertexBytes:mapping length:16 atIndex:0];
    [enc setVertexBytes:extent length:sizeof(extent) atIndex:1];
  } else {
    [enc setRenderPipelineState:(composite ? vox_blur_composite_pipeline : vox_shadow_render_pipeline)];
    [enc setFragmentBytes:mapping length:16 atIndex:0];
    [enc setFragmentBytes:pairs length:28 * 8 atIndex:1];
  }
  [enc setFragmentBytes:info length:6 * sizeof(int) atIndex:2];
  [enc setFragmentTexture:input atIndex:0];
  [enc setFragmentBytes:&count length:sizeof(count) atIndex:3];
  if (count) [enc setFragmentBytes:matrices length:count * 20 * sizeof(float) atIndex:4];
  else [enc setFragmentBytes:&count length:sizeof(count) atIndex:4];
  if (resize) [enc drawPrimitives:MTLPrimitiveTypeTriangleStrip vertexStart:0 vertexCount:4];
  else [enc drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];
  [enc endEncoding];
  return true;
}

static bool vox_shadow_encode_compute(id<MTLCommandBuffer> command, id<MTLTexture> input,
                                     id<MTLTexture> output, float *mapping, float *pairs, int info[6],
                                     const float *matrices, int count) {
  id<MTLComputeCommandEncoder> enc = [command computeCommandEncoder];
  if (!enc) return false;
  [enc setComputePipelineState:vox_shadow_pipeline];
  [enc setTexture:input atIndex:0];
  [enc setTexture:output atIndex:1];
  [enc setBytes:mapping length:16 atIndex:0];
  [enc setBytes:pairs length:28 * 8 atIndex:1];
  [enc setBytes:info length:6 * sizeof(int) atIndex:2];
  [enc setBytes:&count length:sizeof(count) atIndex:3];
  if (count) [enc setBytes:matrices length:count * 20 * sizeof(float) atIndex:4];
  else [enc setBytes:&count length:sizeof(count) atIndex:4];
  [enc dispatchThreads:MTLSizeMake(output.width, output.height, 1)
      threadsPerThreadgroup:MTLSizeMake(16, 16, 1)];
  [enc endEncoding];
  return true;
}

typedef struct {
  int32_t width, height, count, direction;
  float mapping[4];
  const float *matrices;
  int32_t matrix_count;
  int32_t subset[4];
  int32_t kernel_index;
} VoxBlurPass;

static int vox_filter_passes(uint8_t *src, int sw, int sh, int pitch, uint8_t *dst,
                             float *kernels, VoxBlurPass *passes, int length, int channels,
                             const uint8_t *backdrop, int backdrop_pitch) {
  if (!src || !dst || sw <= 0 || sh <= 0 || sw > 16384 || sh > 16384 ||
      pitch < sw * channels || length < 1)
    return 0;
  bool needs_resize = false;
  for (int i = 0; i < length; i++) {
    VoxBlurPass *pass = &passes[i];
    if (pass->direction == VOX_BLUR_RESIZE) {
      if (channels != 4 || i + 1 == length || pass->count != 0 ||
          pass->width <= 2 || pass->height <= 2) return 0;
      needs_resize = true;
    }
    if (pass->matrix_count < 0 || pass->matrix_count > 15 ||
        (pass->matrix_count && (!pass->matrices || channels != 4))) return 0;
    if (pass->width <= 0 || pass->height <= 0 || pass->width > 16384 ||
        pass->height > 16384 || pass->count < 0 || pass->count > 28)
      return 0;
  }
  if (passes[length - 1].matrix_count && !backdrop) return 0;
  if (backdrop && (channels != 4 || backdrop_pitch < passes[length - 1].width * 4)) return 0;
  @autoreleasepool {
    if (!vox_shadow_device) {
      vox_shadow_device = MTLCreateSystemDefaultDevice();
      vox_shadow_queue = [vox_shadow_device newCommandQueue];
    }
    if (!vox_shadow_queue) return 0;
    // Offscreen GG drawing already uses Metal render encoders. Filtering as
    // a render pass keeps the same sampler while sharing that GPU workspace.
    bool render = false;
#if TARGET_OS_OSX && defined(__arm64__)
    if (channels == 1 && vox_shadow_device.hasUnifiedMemory && !getenv("VOX_SHADOW_COMPUTE_FILTER")) {
      if (!vox_shadow_render_attempted) {
        vox_shadow_render_attempted = true;
        vox_shadow_make_pipeline(VoxMask);
      }
      render = vox_shadow_render_pipeline != nil;
    }
#endif
    if (!render && !vox_shadow_pipeline && !vox_shadow_make_pipeline(VoxCompute)) return 0;
    if (backdrop && !vox_blur_composite_pipeline && !vox_shadow_make_pipeline(VoxComposite)) return 0;
    if (needs_resize && !vox_blur_resize_pipeline &&
        !vox_shadow_make_pipeline(VoxResize)) return 0;
    MTLPixelFormat format = channels == 1 ? MTLPixelFormatR8Unorm : MTLPixelFormatRGBA8Unorm;
    MTLTextureDescriptor *sd = [MTLTextureDescriptor
        texture2DDescriptorWithPixelFormat:format
                                     width:sw
                                    height:sh
                                 mipmapped:NO];
    sd.usage = MTLTextureUsageShaderRead;
    sd.storageMode = MTLStorageModeShared;
    id<MTLTexture> input = [vox_shadow_device newTextureWithDescriptor:sd];
    if (!input) return 0;
    [input replaceRegion:MTLRegionMake2D(0, 0, sw, sh)
             mipmapLevel:0 withBytes:src bytesPerRow:pitch];
    // Each pass resolves to bytes before the next pass samples it. The
    // command buffer retains intermediate textures through completion.
    id<MTLCommandBuffer> command = [vox_shadow_queue commandBuffer];
    bool ok = command != nil;
    for (int i = 0; ok && i < length; i++) {
      VoxBlurPass *pass = &passes[i];
      MTLTextureDescriptor *dd = [MTLTextureDescriptor
          texture2DDescriptorWithPixelFormat:format
                                       width:pass->width
                                      height:pass->height
                                   mipmapped:NO];
      // Blend the final sample before quantizing to bytes. Rounding the
      // transparent source first accumulates error across overlapping blurs.
      bool composite = backdrop && i + 1 == length;
      bool draw = render || composite || pass->direction == VOX_BLUR_RESIZE;
      dd.usage = draw ? MTLTextureUsageRenderTarget : MTLTextureUsageShaderWrite;
      if (i + 1 < length) dd.usage |= MTLTextureUsageShaderRead;
      dd.storageMode = i + 1 < length ? MTLStorageModePrivate : MTLStorageModeShared;
      id<MTLTexture> output = [vox_shadow_device newTextureWithDescriptor:dd];
      int info[6] = {pass->count, pass->direction, pass->subset[0], pass->subset[1],
                     pass->subset[2], pass->subset[3]};
      if (output && composite)
        [output replaceRegion:MTLRegionMake2D(0, 0, pass->width, pass->height)
                  mipmapLevel:0 withBytes:backdrop bytesPerRow:backdrop_pitch];
      float *pairs = kernels + 56 * pass->kernel_index;
      ok = output && (draw
          ? vox_shadow_encode_render(command, input, output, pass->mapping, pairs, info, composite, pass->matrices, pass->matrix_count)
          : vox_shadow_encode_compute(command, input, output, pass->mapping, pairs, info, pass->matrices, pass->matrix_count));
      VOX_SHADOW_RELEASE(input);
      input = output;
    }
    if (ok) {
      [command commit];
      [command waitUntilCompleted];
      ok = command.status == MTLCommandBufferStatusCompleted;
    }
    if (ok) {
      [input getBytes:dst bytesPerRow:input.width * channels
           fromRegion:MTLRegionMake2D(0, 0, input.width, input.height) mipmapLevel:0];
    }
    VOX_SHADOW_RELEASE(input);
    return ok;
  }
}

static int vox_shadow_filter_pass(uint8_t *src, int sw, int sh, uint8_t *dst,
                                  int dw, int dh, float *mapping, float *pairs,
                                  int count, int direction) {
  VoxBlurPass pass = {dw, dh, count, direction, {mapping[0], mapping[1], mapping[2], mapping[3]}, NULL, 0, {0}, 0};
  return vox_filter_passes(src, sw, sh, sw, dst, pairs, &pass, 1, 1, NULL, 0);
}
