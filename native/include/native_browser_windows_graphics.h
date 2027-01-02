#pragma once

// Sokol owns the window and swap chain. Keep its hardware path, with Windows'
// built-in software driver for VMs and machines using the basic display driver.
#if defined(_WIN32) && defined(SOKOL_D3D11)
#include <windows.h>
#include <d3d11.h>
#include <stdio.h>

static void vox_clear_d3d11_outputs(IDXGISwapChain **swap_chain,
    ID3D11Device **device, ID3D11DeviceContext **context) {
#ifdef __cplusplus
    if (context && *context) { (*context)->Release(); *context = NULL; }
    if (device && *device) { (*device)->Release(); *device = NULL; }
    if (swap_chain && *swap_chain) { (*swap_chain)->Release(); *swap_chain = NULL; }
#else
    if (context && *context) { (*context)->lpVtbl->Release(*context); *context = NULL; }
    if (device && *device) { (*device)->lpVtbl->Release(*device); *device = NULL; }
    if (swap_chain && *swap_chain) { (*swap_chain)->lpVtbl->Release(*swap_chain); *swap_chain = NULL; }
#endif
}

static HRESULT WINAPI vox_create_d3d11_device_and_swap_chain(
    IDXGIAdapter *adapter, D3D_DRIVER_TYPE driver, HMODULE software, UINT flags,
    const D3D_FEATURE_LEVEL *levels, UINT level_count, UINT sdk_version,
    const DXGI_SWAP_CHAIN_DESC *description, IDXGISwapChain **swap_chain,
    ID3D11Device **device, D3D_FEATURE_LEVEL *level, ID3D11DeviceContext **context) {
    HRESULT result = D3D11CreateDeviceAndSwapChain(adapter, driver, software,
        flags, levels, level_count, sdk_version, description, swap_chain,
        device, level, context);
    if (SUCCEEDED(result) || adapter || driver != D3D_DRIVER_TYPE_HARDWARE)
        return result;
    vox_clear_d3d11_outputs(swap_chain, device, context);
    // Retain hardware rendering when only the optional SDK debug layer is
    // missing. Sokol can request that layer in development builds.
    if (flags & D3D11_CREATE_DEVICE_DEBUG) {
        flags &= ~D3D11_CREATE_DEVICE_DEBUG;
        result = D3D11CreateDeviceAndSwapChain(adapter, driver, software,
            flags, levels, level_count, sdk_version, description, swap_chain,
            device, level, context);
        if (SUCCEEDED(result)) return result;
        vox_clear_d3d11_outputs(swap_chain, device, context);
    }
    result = D3D11CreateDeviceAndSwapChain(NULL, D3D_DRIVER_TYPE_WARP, NULL,
        flags, levels, level_count, sdk_version,
        description, swap_chain, device, level, context);
    if (SUCCEEDED(result)) {
        fputs("Vox: using Direct3D 11 WARP software rendering\n", stderr);
        fflush(stderr);
    }
    return result;
}

// Sokol presents after every frame callback. A callback that submits nothing
// must leave the last image on screen: the next flip-discard back buffer is
// undefined. DXGI_PRESENT_TEST submits no frame, and no vertical blank paces
// the loop then, so sleep until input arrives or timers need servicing.
static int vox_d3d11_frame_held;
static void vox_hold_d3d11_frame(int held) { vox_d3d11_frame_held = held; }
static UINT vox_d3d11_present_flags(UINT flags) {
    if (!vox_d3d11_frame_held) return flags;
    // Sokol sets DO_NOT_WAIT inside Windows' modal move and resize loop.
    if (!(flags & DXGI_PRESENT_DO_NOT_WAIT))
        MsgWaitForMultipleObjectsEx(0, NULL, 8, QS_ALLINPUT, MWMO_INPUTAVAILABLE);
    return DXGI_PRESENT_TEST;
}
// Only Sokol's C-style call is rewritten; the system headers are included above.
#ifndef __cplusplus
#define Present(chain, interval, flags) \
    Present(chain, vox_d3d11_frame_held ? 0 : (interval), vox_d3d11_present_flags(flags))
#endif

// This header is preincluded before Sokol's implementation, without modifying
// the shared V installation or maintaining a private copy of Sokol.
#define D3D11CreateDeviceAndSwapChain vox_create_d3d11_device_and_swap_chain
#endif
