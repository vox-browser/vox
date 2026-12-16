#pragma once
#include <windows.h>
#include <commctrl.h>
#include "../platform/native_state.h"

// Sokol owns one top-level HWND. Keep its styles and window procedure so
// Windows still manages the system menu, resizing, snapping and taskbar.
static RECT vox_drag_region;

// Sokol dispatches synchronously and only forwards the physical scan code.
// Retain the layout-dependent virtual key for the duration of that dispatch.
VOX_NATIVE_STATE WPARAM vox_frame_key;
static unsigned vox_current_virtual_key(void) { return (unsigned)vox_frame_key; }

static LRESULT CALLBACK vox_frame_proc(HWND hwnd, UINT msg, WPARAM wp, LPARAM lp,
                                       UINT_PTR id, DWORD_PTR data) {
    if (msg == WM_KEYDOWN || msg == WM_SYSKEYDOWN) {
        WPARAM previous = vox_frame_key;
        vox_frame_key = wp;
        LRESULT result = DefSubclassProc(hwnd, msg, wp, lp);
        vox_frame_key = previous;
        return result;
    }
    if (msg == WM_NCDESTROY)
        RemoveWindowSubclass(hwnd, vox_frame_proc, id);
    if (msg == WM_GETMINMAXINFO) {
        LRESULT result = DefSubclassProc(hwnd, msg, wp, lp);
        MINMAXINFO *info = (MINMAXINFO *)lp;
        int minimum = MulDiv((int)data, GetDpiForWindow(hwnd), 96);
        if (info->ptMinTrackSize.x < minimum) info->ptMinTrackSize.x = minimum;
        return result;
    }
    if ((msg == WM_NCCALCSIZE || msg == WM_NCHITTEST) &&
        (GetWindowLongW(hwnd, GWL_STYLE) & WS_CAPTION) == WS_CAPTION) {
        if (msg == WM_NCCALCSIZE) {
            // Both forms begin with the proposed window rectangle. Retain
            // the system's side and bottom insets. When maximized the outer
            // sizing border extends past the monitor work area on top too.
            RECT *client = (RECT *)lp;
            RECT outer = *client;
            DefSubclassProc(hwnd, msg, wp, lp);
            client->top = outer.top + (IsZoomed(hwnd) ? client->left - outer.left : 0);
            return 0;
        }
        if (msg == WM_NCHITTEST) {
            POINT p = {(short)LOWORD(lp), (short)HIWORD(lp)};
            RECT client;
            ScreenToClient(hwnd, &p);
            GetClientRect(hwnd, &client);
            if (PtInRect(&client, p)) {
                if (!IsZoomed(hwnd)) {
                    int edge = MulDiv(5, GetDpiForWindow(hwnd), 96);
                    if (p.y < edge) {
                        if (p.x < edge * 2) return HTTOPLEFT;
                        if (p.x >= client.right - edge * 2) return HTTOPRIGHT;
                        return HTTOP;
                    }
                }
                return PtInRect(&vox_drag_region, p) ? HTCAPTION : HTCLIENT;
            }
        }
    }
    return DefSubclassProc(hwnd, msg, wp, lp);
}

static void vox_install_frame(HWND hwnd, int minimum_width) {
    RECT outer;
    if (!hwnd || !GetWindowRect(hwnd, &outer)) return;
    POINT origin = {0, 0};
    if (!ClientToScreen(hwnd, &origin)) return;
    if (!SetWindowSubclass(hwnd, vox_frame_proc, 1, minimum_width)) return;
    // Preserve the launcher's requested client height on first layout.
    SetWindowPos(hwnd, NULL, 0, 0, outer.right - outer.left, outer.bottom - origin.y,
                 SWP_NOMOVE | SWP_NOZORDER | SWP_NOACTIVATE | SWP_FRAMECHANGED |
                 (IsZoomed(hwnd) || IsIconic(hwnd) ? SWP_NOSIZE : 0));
}

static bool vox_update_frame(HWND hwnd, double left, double right, double height, double width) {
    RECT client;
    if (!hwnd || !GetClientRect(hwnd, &client) || width <= 0) return false;
    double scale = client.right / width;
    SetRect(&vox_drag_region, (int)(left * scale + .5), 0,
            (int)(right * scale + .5), (int)(height * scale + .5));
    return IsZoomed(hwnd) != 0;
}
