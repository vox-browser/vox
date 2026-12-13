#ifndef VOX_NATIVE_FRAME_SNAPSHOT_DARWIN_H
#define VOX_NATIVE_FRAME_SNAPSHOT_DARWIN_H
#import <Cocoa/Cocoa.h>
#include "../../platform/native_state.h"

// A renderer may finish a frame with an existing immutable image when its
// caller guarantees that no later drawing targets this frame's bitmap.
// Nested native captures keep their own target and retained image.
typedef struct {
    CGContextRef context;
    CGImageRef image;
    void (*completion)(CGContextRef, CGImageRef);
} VoxFrameSnapshot;
VOX_NATIVE_STATE VoxFrameSnapshot vox_frame_snapshot;

static VoxFrameSnapshot vox_frame_snapshot_begin(CGContextRef context) {
    VoxFrameSnapshot previous = vox_frame_snapshot;
    vox_frame_snapshot = (VoxFrameSnapshot){.context = context};
    return previous;
}

static int vox_frame_snapshot_select(CGContextRef context, CGImageRef image) {
    if (!context || !image || context != vox_frame_snapshot.context
        || vox_frame_snapshot.image || vox_frame_snapshot.completion
        || CGImageGetWidth(image) != CGBitmapContextGetWidth(context)
        || CGImageGetHeight(image) != CGBitmapContextGetHeight(context)) return 0;
    vox_frame_snapshot.image = CGImageRetain(image);
    return 1;
}

// A full-frame cache can retain the publisher's image after replay succeeds.
static int vox_frame_snapshot_observe_completion(CGContextRef context,
    void (*completion)(CGContextRef, CGImageRef)) {
    if (!context || context != vox_frame_snapshot.context
        || vox_frame_snapshot.image || vox_frame_snapshot.completion) return 0;
    vox_frame_snapshot.completion = completion;
    return 1;
}

static void vox_frame_snapshot_complete(CGImageRef image) {
    if (!vox_frame_snapshot.completion) return;
    void (*completion)(CGContextRef, CGImageRef) = vox_frame_snapshot.completion;
    vox_frame_snapshot.completion = NULL;
    completion(vox_frame_snapshot.context, image);
}

static CGImageRef vox_frame_snapshot_copy(CGContextRef context) {
    if (context == vox_frame_snapshot.context && vox_frame_snapshot.image)
        return CGImageRetain(vox_frame_snapshot.image);
    return CGBitmapContextCreateImage(context);
}

static void vox_frame_snapshot_restore(VoxFrameSnapshot previous) {
    if (vox_frame_snapshot.image) CGImageRelease(vox_frame_snapshot.image);
    vox_frame_snapshot = previous;
}
#endif
