# The window

The abstract window state (src/lib/window.lisp, tools/ctil/resolute/window) is what a run knows of its window(s):
their size in logical units and in pixels, scale and DPI, mode (windowed, full screen, borderless), focus,
minimised, close asked, refresh rate, present mode, cursor hidden or captured, and the events that changed them,
each with its stamp. One back end writes it, chosen when the build is configured (`XSPE_WINDOW_HOST`); the
description and the device layers read it in place. As with the audio and the HID state, the build pays and the
run does not: no back end table, no indirection, only the chosen back end's file compiled in.

## The state

`struct ctil_window_state` (window.h) is a structure of arrays. Each per-window field is an array of `CTIL_WIN_N`
(flags, mode, size, pixels, scale, DPI, refresh, present, resizes, the close/resize/focus stamps, the wants, the
title), so one field of all the windows sits together. `CTIL_WIN_N` is 1 unless the build multiplexes a machine's
screens (below). With 1, `CTIL_WIN_I(w)` folds every index to the constant 0, so the multiplexer leaves no index
and no loop in the code.

- **Events**: the back end calls `win_note(w, kind, arg, ns)`. win_note applies the transition (window.c) and,
  when the event changed something, writes a ring entry: `kind | w << 8`, the argument, the stamp. A ConfigureNotify
  for a move, a repeated close, or a focus that did not change writes nothing. `head` counts every entry. A reader
  keeps its own count, so readers never race each other. The run loop's reader (`window-events`, src/lib/window.lisp)
  counts the entries it lost when it falls more than the ring's 64 entries behind. The close and resize stamps
  also stay in the state, so a lost entry loses no close.
- **Wants**: the run's requests (mode, present mode, cursor, fit to a logical size, title) are inline stores of a
  value plus a serial. The next pump applies them. A pump where nothing changed costs one compare.
- **Stamps** are the back end's monotonic nanoseconds (`host-win-now`). sdl3 uses SDL's own event timestamps. x11
  uses CLOCK_MONOTONIC at the pump that takes the event; X's timestamps are server milliseconds on another clock,
  and not every event carries one. A run that ends on a close says at `--log 1` how long after the close it stopped.
- **The reference** (src/lib/window.lisp) models two windows and the none back end's obedient window system. The
  eval and lowered tests (`window_state`, `lower_window_state`) share one transition script and one golden.

## Back ends

| `XSPE_WINDOW_HOST` | is | file | Vulkan | picture in memory |
|---|---|---|---|---|
| `sdl3` | SDL 3's window | winsdl.c | SDL_Vulkan_CreateSurface | streaming texture, locked |
| `x11_xcb` | X11 via XCB | winx11.c | VK_KHR_xcb_surface | MIT-SHM pixmaps |
| `x11_xlib` | X11 via Xlib | winxlib.c | VK_KHR_xlib_surface | XShm (not built yet) |
| `win_raw` | Win32 on its own pump thread | winwin.c | VK_KHR_win32_surface | DIB section (not built yet) |
| `android_sc` | an Android app's window with a child ASurfaceControl (API 29+) | winand.c | VK_KHR_android_surface | the window's buffer, locked; scanout: 3 AHardwareBuffers |
| `android_ndk` | an Android app's ANativeWindow (API 21+) | winand.c | VK_KHR_android_surface | the window's buffer, locked |
| `android_kms` | rooted Android: the display through atomic KMS (API 21+) | winkms.c | — | dumb buffers, also the scanout buffers |
| `android_fbdev` | rooted Android: the framebuffer (every level) | winkms.c | — | the framebuffer, two pages panned |
| `none` | no window system | window.c | — | the platform's direct display, or the screen's own buffer |
| `sdl` | alias: `sdl3` | | | |
| `x11` | alias: `x11_xcb`, then `x11_xlib` | | | |
| `win` | alias: `win_raw` | | | |
| `android` | alias: `android_sc`, `android_ndk` (app); `android_kms`, `android_fbdev` (rooted), by API level | | | |

The rows are `xspe_host_option`'s (cmake/switch.cmake). An alias resolves at configure time to the first
candidate that builds and whose library pkg-config finds, and configure prints the result
(`XSPE_WINDOW_HOST=x11 resolves to x11_xcb`). A concrete name can always be given. A host that cannot build here
is refused, never swapped. The default is sdl where SDL 3 is found, otherwise win on Windows, otherwise x11,
otherwise none. MS-DOS is always none. Metal needs sdl, because its layer is SDL's view.

XCB is preferred over Xlib for three reasons:
- Its requests are sent without waiting for their replies, and the replies are taken when wanted (cookies).
- `xcb_poll_for_event` hands over the buffer it read the event into.
- Xlib's XNextEvent copies every event into the caller's XEvent and keeps its own queue beside the connection's.

Xlib stays as a second back end for systems without XCB. Its pump drains with `XPending` and `XCheckIfEvent`, never
`XNextEvent` on an empty queue.

## Present paths, copies and latency

| path | CPU copies | GPU/server copies | waits |
|---|---|---|---|
| Vulkan, any windowed host | 0 | 2: the presenter's blit into its show image, then the show thread's copy into the swapchain image | the present mode's: FIFO a vblank, MAILBOX none, IMMEDIATE none |
| sdl3, picture | 0: the stores go into the locked texture | 1: the texture's upload (SDL or the driver), plus the scaling draw | SDL_RenderPresent with vsync: a vblank |
| x11_xcb, picture | 0: the stores go into the SHM segment | 1: the server's CopyArea, or Render's Composite when scaled (2 with a compositor) | none at the show; at the next begin, only when both segments are in flight |
| none, offscreen (`--headless`, `--shot`) | 0: the screen's own buffer | — | none |
| none, MS-DOS VBE | 0: the stores go into the LFB, or into an off-screen page flipped with 4F07 at vblank | — | the flip's vblank (planned) |

The Vulkan path's second copy (show image to swapchain) can go: render or blit straight into the acquired image.
That needs the presenter to acquire before the frame's last draw, which costs latency if the acquire blocks. It is
listed as a decision.

The sw rasterizer's flip stores each pixel through `host-scr-put`, an inline store into the back end's memory in
its pixel order (`CTIL_WIN_PIC`: B G R X for X11 and Win32 DIBs, R G B A for SDL). The swizzle happens at the
store, with no pass of its own and no picture of its own.

## Blocking points (the calls as a command ISA)

Each window-system call is kept separate, and whether it blocks is explicit, so a build-time scheduler can order
the calls later. The table lists every call that can wait and what it waits on. All other calls only issue.

| back end | call | waits on | when |
|---|---|---|---|
| all | `win_pump` | nothing (non-blocking drain) | each frame / poll |
| android_* | see [docs/android.md](android.md#blocking-points) | the transaction's OnComplete (android_sc), a free buffer (android_ndk's lock), a pending flip (android_kms), the vblank (android_fbdev's pan) | per show |
| x11_xcb | `xcb_connect`, the atoms, `_NET_SUPPORTING_WM_CHECK`, Render's formats | one round trip, sent together | the first `win_open` |
| x11_xcb | RandR `get_screen_resources_current` | a round trip | open, and on RRScreenChangeNotify |
| x11_xcb | `read_state` (`_NET_WM_STATE`) | a round trip | a PropertyNotify of that atom |
| x11_xcb | `win_pic_begin` | the older show's GetInputFocus reply | only when both segments are in flight (the server's pace) |
| x11_xcb | `pic_free` | a round trip before `shmdt` | a size change, a close |
| sdl3 | `SDL_RenderPresent` with vsync | the vblank | each picture shown |
| sdl3 | SDL's own Win32 move/size loop | the user's drag (DefWindowProc's modal loop) | on Windows only |
| Vulkan | `vkAcquireNextImageKHR`, `vkQueuePresentKHR` | the present mode | the show thread, not the run's |
| win_raw (planned) | none on the run's thread: the window and its message loop run on a pump thread (GetMessage), so DefWindowProc's modal move/size loop (WM_ENTERSIZEMOVE) blocks only that thread | | |

The per-frame order (pump, wants, title, begin, stores, show) belongs to the callers: the screen resolute and
present.c. It is not fixed inside the back ends. Each step is its own entry point.

## Several screens: the multiplexer

A machine declares its screens in its machine.cmake (`XSPE_MACHINE_SCREENS`: 2 for nds and ctr).
`XSPE_WINDOW_MUX` defaults to on for these machines and off for the rest. When it is on with a window system,
`CTIL_WIN_N` is the screen count and the `window-mux` build switch is on. Each window has its own slot of the
state. They share the one non-blocking pump, and the ring tells their events apart by the window bits.
- **Closing either window ends the run**: `window-events` treats any window's close as the run's.
- **x11 placement**: x11 places a multiplexer's windows side by side, the second to the right of the first. A
  window manager may place them again.
- **Present targets**: each window gets its own target (a Vulkan surface and swapchain each, an SHM pair each, a
  texture each). The back ends and their tests already take two windows.
- **With mux off, or on none**: the screens are stitched into one picture as the machine lays them out, exactly as
  before.

Not done yet: the presenters' side. present.c and screen.c drive window 0 only. Also not done: a machine's
present split into per-screen targets, and the byte-identity tests (each window's image against its half of
today's stitched shot).

## The direct display (`none`)

On a platform without a window system, a picture in memory is the platform's own framebuffer, through the
`CTIL_WIN_DIRECT` hook: `win_direct_begin(w, width, height)` and `win_direct_show(w, width, height)`. The hook
takes a window index, so a firmware with several framebuffers can give one to each screen. With one framebuffer,
the screens are stitched into it in the machine's layout.

- **MS-DOS (planned)**: VESA VBE 2.0+, using int 10h 4F00/4F01/4F02 through the DOS loader.
  - The mode is chosen at start for the guest's size: 32 bpp if available, else 16 or 15 bpp, packed at the
    rasterizer's store.
  - The stores go into the linear framebuffer, or into an off-screen page that 4F07 flips at vblank.
  - VGA mode 13h is the fallback when there is no VBE.
- **UEFI GOP (not built)**: one more filler of the same hook: base, pitch, format, size, and an optional flip.
  Where the firmware exposes several GOP framebuffers, there is one per window; otherwise one, stitched.
- **Headless and `--shot`** use the screen's malloc'd buffer on every back end.

## Scanout buffers

`win_scanout_get(w, i, width, height, fourcc, &fd, &stride, &offset)` gives buffer i (0 to 2) of window w as a
dma-buf that the back end owns. `win_scanout_show(w, i, acquire_fence)` shows it once the acquire fence signals
and returns the previous buffer's release fence. These are for x11 (DRI3 PixmapFromBuffers plus Present),
android_kms, the Android SurfaceControl, and i915. Every back end refuses them for now; the x11 implementation
comes next. `win_dxgi_hwnd` (dx12) and `win_dmabuf_present` are declared and refused outside their back ends.
`win_metal_layer` works on sdl3 on Apple.

## Adding a back end

1. Add a row to `xspe_host_option(XSPE_WINDOW_HOST ...)` in cmake/switch.cmake. Set its availability
   (`XSPE_HOST_AVAIL_XSPE_WINDOW_HOST_<name>`) from a library check, and add it to an alias's candidates if it
   has a generic name.
2. In cmake/window.cmake (`xspe_window_target`), add its file, its `CTIL_WINDOW_<NAME>` and family define, and its
   libraries.
3. In the file, define what window.h's "back end's side" declares:
   - `win_now_ns`, `win_available`, `win_open`, `win_close`, `win_pump`;
   - `win_pic_begin` and `win_pic_show`, `win_native`;
   - `win_vk_extensions` and `win_vk_surface`;
   - the refused hooks.

   The pump must never wait. It calls `win_note_injected()` first, notes events through `win_note`, applies the
   wants once per serial, and gives the title once per title serial.
4. Add the back end to tests/window/tests.cmake's `window_backends`. backend.c runs it with 1 and 2 windows.

## Tests

- `window_state`, `lower_window_state`: the transitions, eval and lowered, one golden.
- `window_x11_xcb_{1,2}`:
  - runs on an Xvfb of its own (tests/window/xvfb.sh: the first free display from :90, a fresh cookie, TCP off,
    stopped after);
  - the pictures are read back with GetImage, unscaled and scaled 2x;
  - fit, full screen and back;
  - a Vulkan surface on lavapipe;
  - a close sent by another client (WM_DELETE_WINDOW), checked in the state and the ring.
- `window_sdl3_{1,2}`: the same on SDL's offscreen driver (no readback).
- `present_sdl3`, `present_swgpu`, `run_*`: the presenters and the run loop on the state.

Vulkan in these tests is lavapipe only (`VK_DRIVER_FILES`), never the desktop's GPU.

[XPROTO] [XCB] [ICCCM] [EWMH] [MIT-SHM] [RENDER] [RANDR] [VK-WSI] [SDL3]
