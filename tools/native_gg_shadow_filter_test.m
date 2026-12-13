#include <assert.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "../ggshape/blur_filter_darwin.m"

int main(void) {
  @autoreleasepool {
#if TARGET_OS_OSX && defined(__arm64__)
    id<MTLDevice> device = MTLCreateSystemDefaultDevice();
    if (!device.hasUnifiedMemory) return 0;
    enum { width = 121, height = 113 };
    uint8_t source[width * height], compute[width * height], render[width * height];
    srand(5);
    for (size_t i = 0; i < sizeof(source); ++i) source[i] = (uint8_t)(rand() % 256);
    float weights[56] = {.313f,.306f,1.372f,.191f,-1.372f,.191f,3.1f,.156f,-3.1f,.156f};
    for (int scenario = 0; scenario < 60; ++scenario) {
      int direction = (scenario / 5) % 3;
      int count = scenario % 5 == 0 ? 0 : direction == 2 ? 9 : scenario % 5 == 1 ? 28 : 5;
      float scale_x = scenario % 3 == 1 ? 1.779871f : 1;
      float scale_y = scenario % 3 == 1 ? .750069f : 1;
      float mapping[] = {scale_x, scale_y, (scenario + 1) * .0613f, -(scenario + 1) * .1142f};
      int output_width = width - scenario % 5;
      int output_height = height - scenario % 7;
      unsetenv("VOX_SHADOW_COMPUTE_FILTER");
      assert(vox_shadow_filter_pass(source, width, height, render, output_width, output_height,
          mapping, weights, count, direction));
      assert(vox_shadow_render_pipeline);
      if (scenario == 0) assert(vox_shadow_pipeline == nil);
      setenv("VOX_SHADOW_COMPUTE_FILTER", "1", 1);
      assert(vox_shadow_filter_pass(source, width, height, compute, output_width, output_height,
          mapping, weights, count, direction));
      assert(vox_shadow_pipeline);
      assert(memcmp(render, compute, (size_t)output_width * output_height) == 0);
    }
    puts("60 exact Metal shadow masks across resampling, separable blur and 2D kernels");
#endif
  }
}
