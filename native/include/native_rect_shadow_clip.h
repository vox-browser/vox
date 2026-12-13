#ifndef VOX_NATIVE_RECT_SHADOW_CLIP_H
#define VOX_NATIVE_RECT_SHADOW_CLIP_H

#include <math.h>
#include <stdbool.h>
#include "native_graphite_bridge.h"

// The rectangle is removed by the blurred outer shadow's difference clip.
// Compare whole raster pixels only. An integral cutout edge has full inside
// coverage through the last pixel, including when multisampling is enabled.
static inline bool vox_rect_shadow_clip_is_interior(const VoxGraphiteShape *shape,
    const double *clip, int width, int height) {
    if (shape->fill != 10 || shape->has_underlay || width <= 0 || height <= 0)
        return false;
    const float *matrix = shape->matrix;
    if (matrix[0] != 1 || matrix[4] != 1 || matrix[1] != 0 || matrix[3] != 0
        || matrix[6] != 0 || matrix[7] != 0 || matrix[8] != 1)
        return false;
    const float *rect = shape->underlay_rect;
    for (int i = 4; i < 12; ++i)
        if (rect[i] != 0) return false;
    if (!(rect[2] > 0 && rect[3] > 0))
        return false;
    for (int i = 0; i < 4; ++i)
        if (!isfinite(clip[i]) || !isfinite(rect[i]) || truncf(rect[i]) != rect[i])
            return false;
    if (!isfinite(matrix[2]) || !isfinite(matrix[5])
        || truncf(matrix[2]) != matrix[2] || truncf(matrix[5]) != matrix[5])
        return false;

    double left = fmax(0, floor(clip[0]));
    double top = fmax(0, floor(clip[1]));
    double right = fmin(width, ceil(clip[2]));
    double bottom = fmin(height, ceil(clip[3]));
    // The GPU receives single-precision edges. Reject transforms for which
    // computing the rectangle endpoints in its coordinate space rounds them.
    double source_right = (double)rect[0] + rect[2];
    double source_bottom = (double)rect[1] + rect[3];
    double cutout_left = (double)rect[0] + matrix[2];
    double cutout_top = (double)rect[1] + matrix[5];
    double cutout_right = source_right + matrix[2];
    double cutout_bottom = source_bottom + matrix[5];
    if ((float)cutout_left != cutout_left || (float)cutout_top != cutout_top
        || (float)cutout_right != cutout_right || (float)cutout_bottom != cutout_bottom
        || (float)source_right != source_right || (float)source_bottom != source_bottom)
        return false;
    return left < right && top < bottom && left >= cutout_left && top >= cutout_top
        && right <= cutout_right && bottom <= cutout_bottom;
}

#endif
